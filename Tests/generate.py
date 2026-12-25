from math import floor,sin,radians
from datetime import date,timedelta
import json
epoch=date(1970,1,1)
def s(x):return sin(radians(x))
# Meeus, Astronomical Algorithms, new moon series
def moon(k):
 t=k/1236.85
 e=1-.002516*t-.0000074*t*t
 m=2.5534+29.10535670*k-.0000014*t*t
 p=201.5643+385.81693528*k+.0107582*t*t+.00001238*t**3
 f=160.7108+390.67050284*k-.0016118*t*t-.00000227*t**3
 a=2451550.09765+29.530588853*k+.0001337*t*t-.000000150*t**3
 a+=-.40720*s(p)+.17241*e*s(m)+.01608*s(2*p)+.01039*s(2*f)+.00739*e*s(p-m)-.00514*e*s(p+m)+.00208*e*e*s(2*m)
 a+=-.00111*s(p-2*f)-.00057*s(p+2*f)+.00056*e*s(2*p+m)-.00042*s(3*p)+.00042*e*s(m+2*f)+.00038*e*s(m-2*f)-.00024*e*s(2*p-m)-.00017*s(124.7746-1.5637558*k)
 a+=-.00007*s(p+2*m)+.00004*s(2*p-2*f)+.00004*s(3*m)+.00003*s(p+m-2*f)+.00003*s(2*p+2*f)-.00003*s(p+m+2*f)+.00003*s(p-m-2*f)-.00002*s(p-m+2*f)-.00002*s(3*p+m)+.00002*s(4*p)
 for w,b,c in [(325,299.77-.009173*t*t,.107408),(165,251.88,.016321),(164,251.83,26.651886),(126,349.42,36.412478),(110,84.66,18.206239),(62,141.74,53.303771),(60,207.14,2.453732),(56,154.84,7.30686),(47,34.52,27.261239),(42,207.19,.121824),(40,291.34,1.844379),(37,161.72,24.198154),(35,239.56,25.513099),(23,331.55,3.592518)]:
  a+=w*1e-6*s(b+c*k)
 dt=64+min(80*t,35*t+40*t*t)
 return floor(a-2440587.5+7/24-dt/86400)
def sun(d):
 t=(d-10957.5-7/24)/36525
 m=357.52911+35999.05029*t-.0001537*t*t
 return (280.46646+36000.76983*t+.0003032*t*t+(1.914602-.004817*t-.000014*t*t)*s(m)+(.019993-.000101*t)*s(2*m)+.000289*s(3*m)-.00569-.00478*s(125.04-1934.136*t))%360
moons=[moon(k) for k in range(-1300,1300)]
sectors=[int(sun(d)//30) for d in moons]
anchors=[i for i,v in enumerate(sectors[:-1]) if v<9<=sectors[i+1]]
rows=[]
for i,j in zip(anchors,anchors[1:]):
 year=(epoch+timedelta(days=moons[i])).year
 leap=next(k for k in range(i+1,j) if sectors[k]==sectors[k+1]) if j-i==13 else -1
 n=10
 for k in range(i,j):
  if k!=leap:n+=1
  rows.append([moons[k],year+(n>12),(n-1)%12+1,int(k==leap)])
terms=[[d,int(sun(d+1)//15)] for d in range(rows[0][0],rows[-1][0]) if int(sun(d+1)//15)!=int(sun(d)//15)]
# Approximate crossing in local minutes from midnight (UTC+7).
for row in terms:
 d,index=row
 lo,hi=d,d+1
 for _ in range(24):
  mid=(lo+hi)/2
  if int(sun(mid)//15)==index: hi=mid
  else: lo=mid
 row.append(min(1439,round((hi-d)*1440)))
assert all(b[1]==(a[1]+1)%24 and 14<=b[0]-a[0]<=16 for a,b in zip(terms,terms[1:]))
lookup={epoch+timedelta(days=d):(y,m,l) for d,y,m,l in rows}
for y,m,d in [(2020,1,25),(2023,1,22),(2024,2,10),(2025,1,29),(2026,2,17),(2027,2,6),(2028,1,26)]:
 assert lookup[date(y,m,d)]==(y,1,0)
assert lookup[date(2025,7,25)]==(2025,6,1)
assert lookup[date(2033,12,22)]==(2033,11,1)
assert all(b[0]-a[0] in (29,30) for a,b in zip(rows,rows[1:]))
assert len(set(lookup.values()))==len(rows)
with open('Shared/Viet.json','w') as file:json.dump(dict(months=rows,terms=terms),file,separators=(',',':'))
print(len(rows),'months',len(terms),'terms')