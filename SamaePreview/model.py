# Independent Python model, not a Swift or device test.
import math,itertools
from fractions import Fraction
from bisect import bisect_right

def preview(frames,power,enabled=True,active=True,window=True):
 if not (enabled and active and window and len(frames)>1):return 0
 return 15 if power and all(v is not None and math.isfinite(v) and v>=100 for v in frames) else 30
for frames,normal,low in [([100,100],30,15),([101,200],30,15),([99,400],30,30),([10,100],30,30),([None,100],30,30),([100,math.nan],30,30),([100],0,0),([],0,0)]:
 assert preview(frames,False)==normal and preview(frames,True)==low
 for enabled,active,window in itertools.product((True,False),repeat=3):
  if not all([enabled,active,window]):assert preview(frames,True,enabled,active,window)==0
print('8 rate cases, 56 disabled/inactive/detached checks passed')
checks=0
for delays in ([100,100,100],[100,120,160,200],[99,101,130],[20,20,30,40],[11,14,20],[100,250,500]):
 deadlines=list(itertools.accumulate(delays));t=Fraction(0);index=0;elapsed=0.
 for low in [False,True,False]:
  hz=preview(delays,low)
  for tick in range(hz*20):
   t+=Fraction(1000,hz);elapsed+=1/hz
   if elapsed+1e-9>=delays[index]/1000:
    r=max(0,elapsed-delays[index]/1000);due=(index+1)%len(delays)
    if r>.5:r=0.
    while r+1e-9>=delays[due]/1000:
     r=max(0,r-delays[due]/1000);due=(due+1)%len(delays)
    elapsed=r;index=due
   phase=t%deadlines[-1];expected=bisect_right(deadlines,phase)
   assert expected==index,(t,index,expected,delays)
   start=deadlines[index-1] if index else 0
   assert abs(float(phase-start)/1000-elapsed)<1e-8
   checks+=1
print('Timing vs exact rational reference',checks,'ticks in six 60-second runs, power toggled at 20 and 40 seconds')
class Motion:
 def __init__(self,screen):
  self.screen=screen;self.tokens=set();self.active=True;self.low=False;self.hz=0;self.starts=0;self.stops=0
 def update(self):
  if not self.active or not self.tokens:
   if self.hz:self.stops+=1
   self.hz=0;return
  if not self.hz:self.starts+=1
  self.hz=min(self.screen,60 if self.low else 120)
 def event(self,e):
  if e in ('A','B'):
   empty=not self.tokens;self.tokens.add(e)
   if not empty:return
  elif e in ('a','b'):
   if e.upper() not in self.tokens:return
   self.tokens.remove(e.upper())
   if self.tokens:return
  elif e=='pause':self.active=False
  elif e=='resume':self.active=True
  elif e=='low':self.low=True
  elif e=='normal':self.low=False
  self.update()
for fps in [48,60,80,90,120,144]:
 m=Motion(fps);fast=min(120,fps);slow=min(60,fps)
 for event,expected in zip('A A B low a pause normal low resume normal b b pause resume pause B low resume b'.split(),[fast,fast,fast,slow,slow,0,0,0,slow,fast,0,0,0,0,0,0,0,slow,0],strict=True):
  m.event(event);assert m.hz==expected and m.starts-m.stops==int(bool(expected))
 assert m.starts==m.stops==3
print('114 motion lifecycle/rate steps passed, including duplicate starts and background changes')
