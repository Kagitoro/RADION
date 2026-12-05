"""Bake the pickup interior kit. Run in a separate Blender process with -b -P."""
from pathlib import Path
import math

import bmesh
import bpy
from mathutils import Vector

if not bpy.app.background:
    raise RuntimeError("Run this bake in a separate Blender background process.")

OUT = Path(__file__).resolve().parents[2] / "assets/city/cabin"
OUT.mkdir(exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, rgb, roughness=.8, metal=0, glow=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes.get("Principled BSDF")
    color = tuple(((int(rgb[i:i+2], 16) / 255 + .055) / 1.055) ** 2.4 for i in (0, 2, 4)) + (1,)
    for key, value in (("Base Color", color), ("Metallic", metal), ("Roughness", roughness),
                       ("Emission Color", color), ("Emission Strength", glow)):
        shader.inputs[key].default_value = value
    return mat


vinyl = material("Graphite grained vinyl", "45454a")
cloth = material("Woven slate", "63666b", .96)
piping = material("Upholstery welt", "898378")
black = material("Recessed graphite", "202326")
alloy = material("Satin nickel", "ada79c", .33, .55)
warm = material("Tobacco leather", "845c49")
dial = material("Warm instrument phosphor", "e0cdb0", .65, 0, .65)
amber = material("Safety vermilion", "d6693c", .58, 0, .25)


def xyz(x, y, z):
    # Author in vehicle space, with Y up and +Z through the windscreen.
    return Vector((x, -z, y))


def pad(name, center, size, mat, radius, rake=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=xyz(*center))
    obj = bpy.context.object
    obj.name = name
    obj.dimensions = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bevel = obj.modifiers.new("Mould radius", "BEVEL")
    bevel.width = radius
    bevel.segments = 3
    bpy.ops.object.modifier_apply(modifier=bevel.name)
    for face in obj.data.polygons:
        face.use_smooth = True
    normal = obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    bpy.ops.object.modifier_apply(modifier=normal.name)
    obj.rotation_euler.x = rake
    obj.data.materials.append(mat)
    return obj


def rod(name, start, end, radius, mat, segments=12):
    a, b = xyz(*start), xyz(*end)
    bpy.ops.mesh.primitive_cylinder_add(vertices=segments, radius=radius, depth=(b-a).length, location=(a+b)/2)
    obj = bpy.context.object
    obj.name = name
    obj.rotation_euler = (b-a).to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(mat)
    return obj


def inscription(value, x, y, z, size, mat=dial):
    curve = bpy.data.curves.new("Screen print", "FONT")
    curve.body = value
    curve.size = size
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.resolution_u = 2
    obj = bpy.data.objects.new(value, curve)
    bpy.context.collection.objects.link(obj)
    obj.location = xyz(x, y, z)
    # Read from the seats, looking towards +Z. Driver's right is -X.
    obj.rotation_euler = (math.pi/2, 0, math.pi)
    curve.materials.append(mat)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.convert(target="MESH")
    obj.select_set(False)


def export(name):
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = next(iter(bpy.context.scene.objects))
    bpy.ops.object.join()
    obj = bpy.context.object
    bpy.context.scene.cursor.location = (0, 0, 0)
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    obj.name = name
    bpy.ops.export_scene.gltf(filepath=str(OUT / (name + ".glb")), export_texcoords=False,
                              export_cameras=False, export_lights=False, export_animations=False)
    bpy.ops.object.delete()


# The origin is the centre of the cushion. Raised bolsters leave the hips lower.
pad("Seat pan", (0, -.055, 0), (.54, .13, .46), black, .045)
pad("Seat cushion", (0, .008, 0), (.53, .145, .48), vinyl, .066)
pad("Cushion inset", (0, .068, .018), (.347, .047, .402), cloth, .022)
pad("Reclined back", (0, .286, -.19), (.51, .54, .136), vinyl, .065, .12)
pad("Back insert", (0, .29, -.134), (.343, .433, .065), cloth, .032, .12)
for side in (-1, 1):
    pad("Hip bolster", (side*.217, .075, .0), (.097, .089, .423), vinyl, .043)
    pad("Lumbar bolster", (side*.202, .29, -.122), (.09, .456, .113), vinyl, .043, .12)
    rod("Headrest pin", (side*.074, .50, -.21), (side*.074, .62, -.223), .009, alloy)
    rod("Back piping", (side*.161, .10, -.076), (side*.161, .478, -.124), .0028, piping)
    rod("Cushion piping", (side*.163, .091, -.16), (side*.163, .091, .18), .0028, piping)
for row in range(6):
    y = .13 + row*.061
    pad("Pleated back", (0, y, -.084-(y-.10)*.12), (.303, .011, .008), vinyl, .003)
    pad("Pleated base", (0, .091, -.12+row*.053), (.301, .005, .009), vinyl, .002)
pad("Adjustable headrest", (0, .649, -.235), (.284, .154, .128), vinyl, .056, .10)
export("bucket_seat")

# Front face at Z=0. Instruments, knobs and vents share one baked fascia.
pad("Lower fascia", (0, -.052, .13), (1.54, .248, .255), vinyl, .060)
pad("Padded dash top", (0, .070, .17), (1.57, .118, .37), black, .05)
pad("Crash rail", (0, -.02, -.004), (1.47, .019, .023), alloy, .009)
pad("Glove box", (-.43, -.102, .0), (.49, .118, .033), black, .015)
pad("Glove box lid", (-.43, -.105, -.011), (.477, .106, .030), vinyl, .014)
pad("Glove box pull", (-.43, -.082, -.030), (.080, .013, .012), alloy, .005)
pad("Cluster hood", (.387, .103, .043), (.43, .204, .218), black, .064)
pad("Cluster face", (.387, .098, -.058), (.387, .160, .022), vinyl, .011)


def gauge(x, radius, caption, numbers):
    y = .107
    rod("Gauge bezel", (x, y, -.060), (x, y, -.076), radius, alloy, 36)
    rod("Dial", (x, y, -.077), (x, y, -.080), radius*.92, black, 36)
    for i in range(25):
        a = math.radians(-132 + i*11)
        dx, dy = -math.sin(a), math.cos(a)
        # Start lower left and end lower right as seen from the seat.
        inner = radius*(.72 if i%4 == 0 else .81)
        rod("Graduation", (x+dx*inner,y+dy*inner,-.081), (x+dx*radius*.87,y+dy*radius*.87,-.081),
            radius*(.018 if i%4==0 else .012), amber if i>20 else dial, 5)
        if i%4 == 0:
            inscription(str(numbers[i//4]), x+dx*radius*.59,y+dy*radius*.59,-.082,radius*.226)
    inscription(caption, x, y-radius*.33, -.083, radius*.18)


gauge(.481, .067, "FUEL", ["E","","1/2","","","","F"])
gauge(.301, .067, "TEMP", ["C","","","","","","H"])
for x, angle in ((.481, 75), (.301, 116)):
    a = math.radians(angle)
    rod("Auxiliary needle",(x,.107,-.085),(x+math.cos(a)*.050,.107+math.sin(a)*.050,-.085),.0016,amber,8)
    rod("Spindle",(x,.107,-.084),(x,.107,-.087),.004,alloy)
for x in (-.667, -.076, .076, .67):
    pad("Recessed air outlet", (x,.042,-.020), (.123,.066,.025), black,.009)
    for row in range(4):
        pad("Louvre", (x,.020+row*.014,-.032), (.102,.004,.011), alloy,.002)
pad("Radio surround",(0,-.087,-.010),(.294,.11,.036),black,.012)
pad("Radio display",(0,-.065,-.03),(.159,.035,.013),vinyl,.005)
inscription("FM   98.3",0,-.064,-.038,.022)
for x in (-.114,.114):
    rod("Volume knob",(x,-.070,-.024),(x,-.070,-.053),.019,alloy,18)
for i in range(6):
    pad("Tuner preset",(-.092+i*.037,-.117,-.030),(.027,.015,.013),vinyl,.004)
inscription("KM/H",.39,.056,-.075,.012)
pad("Heater panel",(0,-.162,.012),(.255,.065,.063),vinyl,.021)
for x in (-.079,0,.079):
    rod("Heater dial",(x,-.163,-.015),(x,-.163,-.035),.021,black,20)
    pad("Index",(x,-.153,-.036),(.003,.010,.003),amber,.001)
export("utility_fascia")

# Driver-side door, cabin-facing surface at -X. Mirror it for the other side.
pad("Door liner",(0,0,0),(.052,.399,.80),vinyl,.024)
pad("Upholstered insert",(-.026,.068,-.025),(.035,.135,.62),warm,.017)
pad("Armrest",(-.066,.006,-.011),(.118,.059,.416),black,.026)
pad("Thumb switch",(-.11,.039,.103),(.035,.009,.055),alloy,.004)
pad("Latch cup",(-.048,.132,.174),(.021,.047,.139),black,.010)
pad("Latch lever",(-.060,.135,.161),(.014,.013,.088),alloy,.006)
pad("Map pocket",(-.052,-.133,-.022),(.087,.083,.52),black,.030)
pad("Pocket opening",(-.055,-.092,-.022),(.046,.004,.453),vinyl,.002)
export("door_card")

pad("Tunnel",(0,0,0),(.226,.173,.62),black,.066)
pad("Selector surround",(0,.085,.095),(.177,.025,.253),alloy,.01)
pad("Shift boot",(0,.103,.10),(.126,.041,.17),vinyl,.018)
rod("Lever",(0,.113,.112),(0,.233,.077),.013,alloy)
pad("Gear knob",(0,.240,.078),(.067,.051,.069),warm,.024)
pad("Armrest lid",(0,.11,-.165),(.217,.095,.235),warm,.04)
export("floor_console")
# The rim is centred on the existing steering animation and hand targets.
bpy.ops.mesh.primitive_torus_add(major_segments=44, minor_segments=12, major_radius=.159, minor_radius=.016,
                                rotation=(math.pi/2,0,0))
bpy.context.object.data.materials.append(vinyl)
for polygon in bpy.context.object.data.polygons:
    polygon.use_smooth = True
for side in (-1, 1):
    spoke = pad("Cast spoke",(side*.097,-.003,0),(.132,.030,.027),black,.013)
    spoke.rotation_euler.y = -side*.19
    trim = pad("Spoke trim",(side*.101,-.002,-.014),(.081,.009,.007),alloy,.003)
    trim.rotation_euler.y = -side*.19
    spoke = pad("Lower fork",(side*.035,-.088,0),(.020,.140,.021),black,.009)
    spoke.rotation_euler.y = -side*.22
pad("Horn pad",(0,-.011,-.010),(.154,.103,.055),vinyl,.026)
pad("Inset badge",(0,-.004,-.039),(.041,.014,.004),alloy,.002)
export("steering_wheel")

# Outer door stamping, hinged with its trim and glass in the story vehicle.
enamel = material("Ochre enamel","ff9948",.43)
pad("Door stamping",(0,.756,-.841),(.082,.605,1.676),enamel,.039)
pad("Inner liner",(-.042,.754,-.842),(.033,.547,1.603),vinyl,.016)
pad("Door cap",(-.042,1.035,-.842),(.062,.045,1.615),black,.020)
pad("Stamped shoulder",(.044,.966,-.841),(.026,.069,1.58),enamel,.012)
pad("Side moulding",(.049,.710,-.841),(.024,.041,1.59),black,.011)
pad("Moulding cap",(.062,.718,-.841),(.005,.009,1.52),alloy,.002)
export("door_skin")

# Match the open city pickup to the fixed passenger camera, hinge and exit path.
# Shorten the cargo bed locally to keep both bumpers within the street collider.
source = OUT.parent / "traffic/pickup_open_cabin.glb"
bpy.ops.import_scene.gltf(filepath=str(source))

def fit(point):
    x, y, h = point
    z = -y
    if z < -.47:
        z = -.98 + (z+.47)*.69
    elif z < 1.03:
        z = -.98 + (z+.47)*1.31
    else:
        z = .985 + (z-1.03)*.92
    return Vector((x*1.055, -z, h*.86))


for obj in list(bpy.context.scene.objects):
    if obj.type != "MESH":
        continue
    # The cab uses its own opening doors, pillars, mirrors and thin window panes.
    mesh = obj.data.copy()
    obj.data = mesh
    bm = bmesh.new()
    bm.from_mesh(mesh)
    matrix = obj.matrix_world.copy()
    remove = []
    for face in bm.faces:
        center = matrix @ face.calc_center_median()
        if (obj.name == "utility-pickup_4" or
            obj.name in {"utility-pickup_2", "utility-pickup_8"} or
            (obj.name == "utility-pickup_1" and -center.y > .99) or
            (obj.name == "utility-pickup_5" and abs(center.y) < 1.1)):
            remove.append(face)
    bmesh.ops.delete(bm, geom=remove, context="FACES")
    if not bm.faces:
        bm.free()
        bpy.data.objects.remove(obj, do_unlink=True)
        continue
    wheel = obj.parent
    while wheel and not wheel.name.startswith("Axle-"):
        wheel = wheel.parent
    inv = matrix.inverted()
    for vertex in bm.verts:
        p = matrix @ vertex.co
        # Keep tyres round and their spin axes centred.
        if wheel:
            origin = wheel.matrix_world.translation
            p = origin + (p-origin)*.86
        else:
            p = fit(p)
        vertex.co = inv @ p
    bm.to_mesh(mesh)
    bm.free()
for obj in bpy.context.scene.objects:
    if obj.name.startswith("Axle-"):
        pivot = obj.matrix_world.copy()
        hub = fit(pivot.translation)
        hub.x = math.copysign(.91, hub.x)
        pivot.translation = hub
        obj.matrix_world = pivot
# Shaped fenders follow the actual axle centres. Keep the wheels independent.
paint = bpy.data.materials["orange"]
cream = bpy.data.materials["cream"]


def skin(name, verts, faces, mat, radius=.012):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([xyz(*v) for v in verts], [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    bevel = obj.modifiers.new("Pressed edge", "BEVEL")
    bevel.width = radius
    bevel.segments = 3
    normal = obj.modifiers.new("Stamped normals", "WEIGHTED_NORMAL")
    return obj


def loft(name, sections, mat, bevel=.012):
    count = len(sections[0])
    faces = [tuple(range(count)),tuple(range((len(sections)-1)*count,len(sections)*count))]
    for row in range(len(sections)-1):
        for i in range(count):
            a = row*count+i
            b = row*count+(i+1)%count
            faces.append((a,b,b+count,a+count))
    return skin(name,[p for ring in sections for p in ring],faces,mat,bevel)


sections = []
for z, width, top in ((.84,.889,1.072),(1.08,.929,1.081),(1.87,.921,1.017),(2.28,.875,.964),(2.36,.825,.913)):
    sections.append([(x,y,z) for x,y in [(-width,.81),(-width,top-.08),(-width+.11,top-.018),
                                         (-width+.31,top),(width-.31,top),(width-.11,top-.018),
                                         (width,top-.08),(width,.81)]])
loft("Pressed bonnet",sections,paint,.023)
pad("Nose panel",(0,.749,2.254),(1.78,.335,.162),paint,.055)
pad("Radiator recess",(0,.737,2.338),(.894,.244,.055),black,.027)
for row in range(5):
    pad("Grille blade",(0,.65+row*.04,2.367),(.85,.013,.014),alloy,.005)
for side in (-1,1):
    for axle, front in ((1.565,True),(-1.718,False)):
        stations = [(axle-.59,.51)]
        for i in range(19):
            angle = math.pi - i*math.pi/18
            stations.append((axle+.453*math.cos(angle),.397+.453*math.sin(angle)))
        stations.append((axle+.59,.51))
        rings = []
        for z,edge in stations:
            hump = max(0,1-((z-axle)/.64)**2)
            top = (.89 if front else .91)+.07*hump
            rings.append([(side*x,y,z) for x,y in ((.833,top-.015),(.945,top),(1.035,top-.038),
                                                    (1.058,edge+.041),(1.040,edge),(.833,edge+.006))])
        loft("Pressed wing",rings,paint,.012)
        # A dark wheel-arch lip separates tyre rubber from the bodywork at night.
        lip = []
        for z,edge in stations[1:-1]:
            lip.append([(side*x,y,z) for x,y in ((1.040,edge),(1.048,edge+.006),
                                                  (1.053,edge+.027),(1.043,edge+.027))])
        loft("Wing welt",lip,black,.003)
    pad("Sill step",(side*.917,.486,-.05),(.147,.071,1.81),black,.027)
    pad("Sill tread",(side*.947,.523,-.05),(.086,.011,1.63),alloy,.005)
    rod("Headlamp bezel",(side*.648,.795,2.313),(side*.648,.795,2.36),.119,alloy,36)
    rod("Fluted headlamp",(side*.648,.795,2.359),(side*.648,.795,2.368),.102,cream,36)
    for i in range(-3,4):
        h = math.sqrt(.092**2-(i*.023)**2)
        rod("Lens flute",(side*.648+i*.023,.795-h,2.369),(side*.648+i*.023,.795+h,2.369),.0025,dial,6)
    pad("Side marker",(side*.929,.79,2.101),(.014,.039,.118),amber,.006)
    pad("Rear lamp housing",(side*.73,.915,-2.376),(.148,.109,.045),black,.016)
    pad("Rear lamp lens",(side*.73,.915,-2.403),(.123,.086,.018),amber,.008)
    rod("Wiper arm",(side*.56,1.073,.939),(side*.40,1.091,.927),.009,black)
    rod("Wiper blade",(side*.40-.184,1.089,.930),(side*.40+.184,1.089,.930),.011,black)
# Bake the fixed sheet metal together. Animated axles retain their original pivots.
bpy.ops.object.select_all(action="DESELECT")
fixed = [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.parent]
for obj in fixed:
    obj.select_set(True)
bpy.context.view_layer.objects.active = fixed[0]
bpy.ops.object.convert(target="MESH")
bpy.ops.object.join()
bpy.context.object.name = "Coachwork"
bpy.ops.export_scene.gltf(filepath=str(OUT / "kir_pickup_shell.glb"), export_animations=False)
