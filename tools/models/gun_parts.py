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


def ak47():
	b = Builder()
	steel, dark, wood, wood2 = '3a3f47', '1d2024', 'a0561f', '7d3f14'
	b.box((0.27, 0.07, 0.055), (0.0, 0.035, 0), steel, 0.008)                     # receiver
	b.cyl(0.028, 0.25, (-0.005, 0.07, 0), dark, 'x', bevel=0.006)                 # rounded top cover
	b.prism([(-0.13, 0.055), (-0.13, -0.005), (-0.4, -0.085), (-0.41, 0.03)], 0.05, (0, 0, 0), wood)     # stock
	b.box((0.016, 0.125, 0.054), (-0.412, -0.027, 0), dark, 0.004, (0, 0, 4))     # butt plate
	b.prism([(-0.105, 0.005), (-0.05, 0.005), (-0.085, -0.125), (-0.14, -0.11)], 0.045, (0, 0, 0), wood2)   # pistol grip
	# the banana magazine: the part everybody knows it by
	for k in range(6):
		a = math.radians(6 + k * 8)
		b.box((0.078, 0.052, 0.04), (0.07 + 0.3 * (1 - math.cos(a)) + 0.012 * k, -0.01 - 0.3 * math.sin(a) + 0.012, 0), dark if k % 2 else '2b2f35', 0.006, (0, 0, 6 + k * 8))
	b.torus(0.026, 0.006, (-0.03, -0.018, 0), dark, 'z')                          # trigger guard
	b.box((0.008, 0.03, 0.01), (-0.028, -0.012, 0), steel, 0.002)
	b.box((0.17, 0.055, 0.062), (0.215, 0.03, 0), wood, 0.014)                    # lower handguard
	b.box((0.14, 0.036, 0.05), (0.21, 0.078, 0), wood2, 0.012)                    # upper handguard
	b.cyl(0.015, 0.09, (0.32, 0.08, 0), steel, 'x', bevel=0.003)                  # gas tube
	b.cyl(0.013, 0.26, (0.4, 0.04, 0), dark, 'x', bevel=0.003)                    # barrel
	b.cyl(0.02, 0.05, (0.535, 0.04, 0), steel, 'x', bevel=0.004)                  # muzzle
	b.box((0.02, 0.055, 0.02), (0.365, 0.065, 0), steel, 0.004)                   # gas block
	b.box((0.022, 0.05, 0.018), (0.475, 0.065, 0), steel, 0.004)                  # front sight
	b.torus(0.017, 0.005, (0.475, 0.1, 0), steel, 'x')
	b.box((0.04, 0.02, 0.026), (0.115, 0.1, 0), steel, 0.004)                     # rear sight
	b.cyl(0.007, 0.05, (0.04, 0.055, 0.045), 'b9bec6', 'z', bevel=0.002)          # charging handle
	b.box((0.1, 0.01, 0.006), (-0.02, 0.045, 0.029), 'b9bec6', 0.002, (0, 0, -8))   # selector
	for s in (-1, 1):                                                             # a bow, because it is Christmas
		b.ball(0.024, (-0.27 + 0.026 * s, 0.05, 0.0), 'd0202a', (1.2, 0.8, 0.7), seg=10)
	b.ball(0.014, (-0.27, 0.052, 0.0), 'f2c21a', seg=8)
	return [b.join('ak47')]


MODELS = {'gun': gun, 'ak47': ak47}
