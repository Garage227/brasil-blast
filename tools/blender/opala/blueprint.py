"""Hero car blueprint, traced from Daniel's Opala reference photos (2026-12-18).

Side profile: lartbr Opala SS side photo (2048x1464), scaled so the wheelbase matches the
game's axles (-1.22 / 1.47, 2.69 m): 2.434 mm per pixel, ground line from the tyre contacts.
Front and rear: the straight-on front and rear photos (body 1.755 m wide). Detail cues from the
1976 standard coupe (viabella), Daniel's favourite. Shapes and proportions only: no names, no
badges. Godot space: x right, y up from the ground, -z forward."""

PX = 0.002434


def _g(xp):                    # ground line in the side photo (tyre contacts 550,1150 / 1655,1175)
    return 1150.0 + (xp - 550.0) * (25.0 / 1105.0)


def side(xp, yp):
    """Photo pixel -> (z, y) in car space."""
    return (-1.22 + (1655.0 - xp) * PX, (_g(xp) - yp) * PX)


AXLES = (-1.22, 1.47)
WHEEL_R = 0.335
# Wheel arches, fitted to the arch edges traced in the side photo: a wide flat arc whose top
# sits lower than the tyre top (the tyre tucks up behind the lip), edges at y 0.42.
# (half width at y 0.42, top height). Tops lifted ~2 cm over the photo for suspension travel.
# The photo's edge is the outside of a 3.5 cm black lip, so the opening is that much smaller.
ARCHES = {"front": (0.335, 0.625), "rear": (0.37, 0.645)}
ARCH_LIP = 0.035


def arch_circle(which):
    a, top = ARCHES[which]
    d = top - 0.42
    r = (a * a + d * d) / (2 * d)
    return top - r, r                # centre height, radius
Z_NOSE, Z_TAIL = side(1938, 0)[0], side(80, 0)[0]          # fascia and tail panel planes
Z_BUMPER_F, Z_BUMPER_R = side(1952, 0)[0], side(60, 0)[0]   # bumper faces stand proud of them

# Centre-line top of the whole car, nose to tail (hood ridge, windscreen, roof, rear glass,
# deck), traced off the photo's top silhouette.
TOP = [side(*p) for p in [
    (1920, 859), (1888, 838), (1840, 812), (1760, 807), (1680, 795),
    (1600, 786), (1520, 785), (1440, 789), (1345, 782),        # cowl, windscreen base
    (1290, 700), (1240, 640), (1200, 608), (1152, 599), (1072, 593), (960, 592), (832, 592),
    (768, 596), (704, 607), (640, 632), (576, 656), (500, 683), (420, 707), (360, 725),   # rear glass base
    (304, 739), (240, 751), (176, 766), (128, 777)]] + [(None, 0.82)]
TOP[-1] = (Z_TAIL, 0.822)
TOP.insert(0, (Z_NOSE, 0.79))       # lip clears the grille top all the way across (was 0.745: the lip dipped over it)
TOP.sort()
Z_WS = side(1345, 0)[0]        # windscreen base (cowl)          -0.465
Z_HEADER = side(1205, 0)[0]    # windscreen header               -0.125
Z_RW = side(360, 0)[0]         # rear glass base                  1.932
Z_ROOF_END = side(700, 0)[0]   # rear glass top                   1.104

# Plan view: half width at the shoulder (body 1.755 m), squared nose and tail.
HW = [(Z_NOSE, 0.835), (Z_NOSE + 0.03, 0.862), (-1.70, 0.874), (-1.20, 0.877), (0.0, 0.877),
      (1.40, 0.879), (2.25, 0.872), (2.45, 0.862), (2.55, 0.845), (Z_TAIL - 0.02, 0.815), (Z_TAIL, 0.79)]

# Heights along the side (y over z): rocker bottom, top of the black lower band (SS paint),
# the shoulder crease, the belt (window sill).
ROCKER = [(Z_NOSE, 0.27), (-1.75, 0.25), (-1.20, 0.215), (1.47, 0.215), (2.20, 0.27), (Z_TAIL, 0.32)]
BAND = [(Z_NOSE, 0.455), (-1.2, 0.43), (-0.6, 0.39), (0.6, 0.39), (1.47, 0.44), (Z_TAIL, 0.50)]
SHOULDER = [(Z_NOSE, 0.77), (Z_NOSE + 0.05, 0.80), (-1.60, 0.845), (-0.50, 0.872), (0.80, 0.880),
            (1.90, 0.872), (2.45, 0.845), (Z_TAIL, 0.80)]
BELT = [(Z_WS, 0.93), (-0.10, 0.958), (0.70, 0.972), (1.30, 0.99), (Z_RW, 1.01)]

# Window (daylight opening) in side view, traced: A-pillar rear edge, roof rail, the rounded
# rear quarter, the sill. Godot (z, y).
DLO = [side(*p) for p in [(1338, 772), (1290, 712), (1240, 650), (1212, 618), (1150, 612),
                          (900, 612), (770, 616), (715, 628), (672, 650), (648, 682), (642, 712),
                          (650, 735), (700, 752), (900, 762), (1150, 768)]]
Z_VENT = side(1165, 0)[0]      # vent window post
Z_QTR = side(880, 0)[0]        # door glass / quarter glass split
Z_DOOR = (side(1335, 0)[0], side(855, 0)[0])   # door front / rear shut lines

ROOF_HW = 0.645                # roof rail half width (tumblehome from the 0.80 sill)
SILL_HW = 0.795

# Front (straight-on photo, scaled to 1.755 m): grille 1.0 m wide, lamp recesses 21 cm, amber
# pods 7-8 cm at the very corners, all between y 0.51 and 0.745; blade bumper 0.42-0.52.
GRILLE = (0.505, 0.512, 0.742)         # half width, y0, y1
LAMP_X = 0.660                          # headlamp centre (r 0.088) in a 0.205 m square recess
LAMP_R = 0.088
POD = (0.795, 0.865)                    # amber pod x range (wraps the corner)
FRONT_BUMPER = (0.415, 0.525)
# Rear (straight-on rear photo): four round lamps r 0.072 at x 0.49 / 0.67, y 0.70; filler cap.
TAIL_LAMPS = [(0.493, 0.70), (0.668, 0.70)]
TAIL_LAMP_R = 0.070
REAR_BUMPER = (0.485, 0.585)

# Shut lines.
HOOD = (-1.885, -0.585, 0.615)          # front z, rear z, side x (the valley inside the fenders)
BOOT = (2.00, 2.615, 0.70)
