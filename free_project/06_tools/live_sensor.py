"""Local live sensor viewer. Includes optional FPGA endpoint polling observations."""
import csv
import sys
import time
from pathlib import Path
from collections import deque
from datetime import datetime
import tkinter as tk
from tkinter import ttk, messagebox
sys.path.insert(0, str(Path(__file__).parent / 'live_deps'))
import serial
from serial.tools import list_ports

FIELDS = 'record elapsed_ms ambient illuminated difference adc_ok spi_status clipped adc_errors spi_errors endpoint endpoint_ms'.split()

def parse(line):
    try:
        parts = line.strip().split(',')
        if len(parts) not in (10,12) or not all(p.isdigit() for p in parts):
            return None
        v = list(map(int, parts))
        if any(x > 4095 for x in v[2:5]) or v[5] not in (0,1) or v[7] not in (0,1):
            return None
        if len(v)==12 and v[10] not in (0,1):
            return None
        if len(v)==10:
            v += ['', '']  # Legacy firmware: unknown, never assume zero.
        return v
    except (ValueError, UnicodeError):
        return None

class Viewer:
    def __init__(self, root):
        self.root=root
        root.title('광센서 실시간 그래프 — STM ADC')
        root.geometry('1080x720')
        self.ser=None; self.file=None; self.raw=None; self.buf=b''
        self.points=deque(maxlen=15000); self.last=None; self.segment=0
        self.rows=0; self.gaps=0; self.bad=0; self.last_rx=0
        self.port=tk.StringVar(); self.window=tk.StringVar(value='20')
        self.auto=tk.BooleanVar(value=True)
        self.status=tk.StringVar(value='포트를 선택하고 연결을 누르세요. 기존 CMD 기록 창은 닫아주세요.')
        self.values=tk.StringVar(value='LED OFF —     LED ON —     차이 —')
        self.path=tk.StringVar(value='연결하면 CSV와 원본 로그를 자동 저장합니다. 보드 RESET은 필요 없습니다.')
        bar=ttk.Frame(root,padding=10); bar.pack(fill='x')
        self.combo=ttk.Combobox(bar,textvariable=self.port,width=12,state='readonly'); self.combo.pack(side='left')
        ttk.Button(bar,text='포트 새로고침',command=self.refresh).pack(side='left',padx=5)
        self.connect_button=ttk.Button(bar,text='연결 · 기록 시작',command=self.connect); self.connect_button.pack(side='left')
        ttk.Button(bar,text='중지 · 저장',command=self.stop).pack(side='left',padx=5)
        ttk.Label(bar,text='표시 구간(초)').pack(side='left',padx=8)
        ttk.Combobox(bar,textvariable=self.window,values=['10','20','60','120'],width=5,state='readonly').pack(side='left')
        ttk.Checkbutton(bar,text='세로축 자동 확대',variable=self.auto).pack(side='left',padx=10)
        ttk.Label(root,textvariable=self.values,font=('맑은 고딕',15)).pack(anchor='w',padx=15)
        ttk.Label(root,text='파랑: LED OFF   주황: LED ON   초록: 차이값  |  단위: ADC counts (0–4095)').pack(anchor='w',padx=15,pady=5)
        self.canvas=tk.Canvas(root,bg='#fafcff',highlightthickness=0); self.canvas.pack(fill='both',expand=True,padx=10)
        ttk.Label(root,textvariable=self.status,wraplength=1040).pack(anchor='w',padx=15,pady=5)
        ttk.Label(root,text='ADC 오류·포화는 빨간 선, 순번/시간 역행은 보라색 선. FPGA 판정은 상단 endpoint로 표시·저장합니다. 필터값은 표시하지 않습니다.').pack(anchor='w',padx=15)
        ttk.Label(root,textvariable=self.path,wraplength=1040).pack(anchor='w',padx=15,pady=8)
        root.protocol('WM_DELETE_WINDOW',self.close)
        self.refresh(); root.after(40,self.poll); root.after(100,self.draw)

    def refresh(self):
        ports=[p.device for p in list_ports.comports()]
        self.combo['values']=ports
        if self.port.get() not in ports: self.port.set(ports[0] if ports else '')

    def connect(self):
        if self.ser: return
        try:
            s=serial.Serial(port=None,baudrate=115200,timeout=0)
            s.dtr=False; s.rts=False; s.port=self.port.get(); s.open(); s.reset_input_buffer()
            self.ser=s
            folder=Path(__file__).resolve().parents[1]/'evidence'/'sensor_live'
            folder.mkdir(parents=True,exist_ok=True)
            stamp=datetime.now().strftime('%Y%m%d_%H%M%S_%f')
            dest=folder/(stamp+'.csv')
            self.file=dest.open('x',newline='',encoding='utf-8')
            self.raw=(folder/(stamp+'_raw.txt')).open('x',encoding='utf-8')
            self.writer=csv.writer(self.file); self.writer.writerow(FIELDS+['segment','pc_elapsed_ms'])
            self.points.clear(); self.buf=b''; self.discard=True
            self.last=None; self.segment=0; self.rows=0; self.gaps=0; self.bad=0
            self.origin=time.monotonic(); self.last_rx=self.origin; self.flush_at=self.origin
            self.path.set(str(dest)); self.connect_button.configure(state='disabled')
            self.status.set('연결됨 — 센서 데이터를 기다리는 중')
        except Exception as e:
            self.stop(); messagebox.showerror('연결 실패',str(e)+'\nCMD 기록 창 또는 Serial Monitor를 닫고 다시 연결하세요.')

    def consume(self,line,now):
        self.raw.write(line+'\n')
        v=parse(line)
        if v is None: return
        self.last_rx=now
        discontinuity=False
        if self.last:
            if v[0]<=self.last[0] or v[1]<self.last[1]:
                self.segment+=1; discontinuity=True
            if v[0]!=self.last[0]+1: self.gaps+=1; discontinuity=True
        self.last=v; self.rows+=1
        invalid=(not v[5] or bool(v[7])); self.bad+=int(invalid)
        elapsed=now-self.origin
        self.writer.writerow(v+[self.segment,round(elapsed*1000)])
        self.points.append((elapsed,v[2:5],invalid,discontinuity))
        self.values.set(f'LED OFF {v[2]:4d}     LED ON {v[3]:4d}     차이 {v[4]:4d}     FPGA endpoint {v[10] if v[10] != "" else "미지원"}')
        self.status.set(f'수신 {self.rows:,}개 | 순번 불연속 {self.gaps} | 역행 구간 {self.segment} | ADC 오류/포화 {self.bad} | SPI 상태 {v[6]} (0=성공, 255=생략)')

    def poll(self):
        try:
            if self.ser:
                now=time.monotonic()
                data=self.ser.read(min(self.ser.in_waiting,65536))
                self.buf+=data
                while b'\n' in self.buf:
                    line,self.buf=self.buf.split(b'\n',1)
                    if self.discard: self.discard=False; continue
                    self.consume(line.decode('ascii',errors='replace').strip(),now)
                if len(self.buf)>8192:
                    self.raw.write('#INVALID_OVERSIZE '+repr(self.buf)+'\n'); self.buf=b''
                if now-self.flush_at>=1:
                    self.file.flush(); self.raw.flush(); self.flush_at=now
                if now-self.last_rx>3:
                    self.status.set('3초 이상 유효 데이터 없음 — STM 실행 상태와 포트/115200 설정을 확인하세요.')
        except Exception as e:
            self.stop(); self.status.set('통신 중단, 받은 기록은 저장됨: '+str(e))
        self.root.after(40,self.poll)

    def draw(self):
        c=self.canvas; c.delete('all'); w=max(c.winfo_width(),400); h=max(c.winfo_height(),250)
        left=65; top=25; right=w-20; bottom=h-40
        end=(time.monotonic()-self.origin) if self.ser else (self.points[-1][0] if self.points else 0)
        span=float(self.window.get()); begin=max(0,end-span); end=max(span,end)
        points=[p for p in self.points if p[0]>=begin]
        ymax=4095 if not self.auto.get() else max(100,min(4095,max((max(p[1]) for p in points),default=100)*1.1))
        for i in range(5):
            y=bottom-(bottom-top)*i/4
            c.create_line(left,y,right,y,fill='#dfe5ec'); c.create_text(left-8,y,text=str(round(ymax*i/4)),anchor='e')
            x=left+(right-left)*i/4
            c.create_text(x,bottom+18,text=f'{begin+(end-begin)*i/4:.1f}s')
        for channel,color in enumerate(('#2475cb','#e58a17','#15965e')):
            coords=[]
            for t,values,invalid,disc in points:
                x=left+(right-left)*(t-begin)/(end-begin)
                if invalid or disc:
                    if len(coords)>=4: c.create_line(*coords,fill=color,width=2)
                    coords=[]
                    if channel==0: c.create_line(x,top,x,bottom,fill='#dc5555' if invalid else '#9a6ac0',dash=(2,4))
                    if invalid: continue
                coords.extend((x,bottom-(bottom-top)*values[channel]/ymax))
            if len(coords)>=4: c.create_line(*coords,fill=color,width=2)
        self.root.after(100,self.draw)

    def stop(self):
        if self.ser: self.ser.close(); self.ser=None
        for name in ('file','raw'):
            f=getattr(self,name)
            if f: f.close(); setattr(self,name,None)
        self.connect_button.configure(state='normal')
        self.status.set(f'중지됨 — {self.rows:,}개 저장 완료. 그래프는 마지막 구간을 유지합니다.')

    def close(self):
        self.stop(); self.root.destroy()

if __name__=='__main__':
    root=tk.Tk(); app=Viewer(root)
    if '--smoke-test' in sys.argv:
        root.withdraw(); root.after(400,app.close)
    root.mainloop()
