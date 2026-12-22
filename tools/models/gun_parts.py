"""The guns that came on the belt. Imported by gifts.py. Godot axes: +x is where the barrel points."""
import math
from lib import Builder


def gun():
	b = Builder()
	b.box((0.24, 0.09, 0.07), (0.03, 0.05, 0), '3a3f47', 0.015)                 # frame
	b.cyl(0.026, 0.2, (0.22, 0.06, 0), '22262b', 'x', bevel=0.006)               # barrel
	b.cyl(0.02, 0.012, (0.325, 0.06, 0), 'ff7a1a', 'x', bevel=0.002)             # orange tip: HR insists it is a toy
	b.cyl(0.048, 0.07, (0.02, 0.06, 0), '5a606b', 'z', bevel=0.008)              # cylinder
	for a in range(0, 360, 60):
		b.ball(0.012, (0.02 + 0.03 * math.cos(math.radians(a)), 0.06 + 0.03 * math.sin(math.radians(a)), 0.036), 'c9a227', seg=8)
	b.box((0.08, 0.17, 0.065), (-0.085, -0.055, 0), '7a4a22', 0.02, (0, 0, -14))   # grip
	b.box((0.06, 0.012, 0.067), (-0.085, -0.03, 0), '5a3416', 0.004, (0, 0, -14))
	b.torus(0.03, 0.008, (0.0, -0.03, 0), '22262b', 'z')                          # trigger guard
	b.box((0.012, 0.04, 0.012), (0.0, -0.02, 0), '22262b', 0.003)
	b.box((0.03, 0.03, 0.02), (-0.08, 0.1, 0), '22262b', 0.006)                   # hammer
	b.box((0.02, 0.02, 0.012), (0.3, 0.09, 0), '22262b', 0.004)                   # sight
	return [b.join('gun')]


def blunderbuss():
	b = Builder()
	b.box((0.34, 0.085, 0.075), (-0.16, -0.03, 0), '7a4a22', 0.02, (0, 0, -6))    # stock
	b.box((0.1, 0.11, 0.07), (-0.3, -0.05, 0), '6b3f1c', 0.02, (0, 0, -12))
	b.cyl(0.032, 0.36, (0.16, 0.03, 0), 'c9962e', 'x', bevel=0.006)               # brass barrel
	b.cyl(0.035, 0.1, (0.38, 0.03, 0), 'c9962e', 'x', r2=0.085, bevel=0.006)      # the bell
	b.torus(0.085, 0.01, (0.43, 0.03, 0), 'e0b44a', 'x')
	for x in (0.02, 0.24):
		b.torus(0.036, 0.008, (x, 0.03, 0), 'e0b44a', 'x')
	b.box((0.05, 0.05, 0.03), (-0.02, 0.06, 0), '3a3f47', 0.008)                  # flintlock
	b.torus(0.028, 0.007, (-0.05, -0.07, 0), '3a3f47', 'z')
	b.ball(0.02, (0.06, 0.09, 0.04), 'd0202a', (1.4, 0.6, 0.4), seg=8)           # a bow, because it is Christmas
	return [b.join('blunderbuss')]


MODELS = {'gun': gun, 'blunderbuss': blunderbuss}
