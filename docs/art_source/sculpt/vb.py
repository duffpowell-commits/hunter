import sys
from pricebody import *;from pricehead import *
import pricehead as PH
L=suit();c=[e for e in L];h=[e for e in head_() if e['k'] in('skin','neck')] if len(sys.argv)>1 else []
look(c+h,(0,-45),(700,700),4.2,120,.42,out='../out/nk.png')
