extends RefCounted
## Nombre, kg por unidad, límite por pila y durabilidad máxima.
const ITEMS := {
	"wood": ["Madera",1.15,12,0], "stone":["Piedra",0.8,12,0],
	"ore":["Mena de hierro",1.3,8,0], "fiber":["Fibra vegetal",0.08,20,0],
	"berries":["Bayas",0.12,15,0], "stick":["Palos",0.28,16,0],
	"plank":["Tablones",0.82,10,0], "axe":["Hacha de piedra",1.8,1,24],
	"iron_axe":["Hacha de hierro",2.0,1,60], "pickaxe":["Pico de piedra",2.1,1,18],
	"bandage":["Venda de fibras",0.15,8,0], "raw_meat":["Carne cruda",0.55,8,0],
	"cooked_meat":["Carne asada",0.45,8,0], "berry_stew":["Compota de bayas",0.25,8,0],
	"fire":["Hoguera",3.8,4,0],
	"floor":["Suelo de tablones",3.2,4,0], "wall":["Muro de tablones",2.6,4,0],
	"shelter":["Cobertizo",5.2,3,0], "bench":["Mesa de trabajo",4.8,3,0]
}
const RECIPES := {
	"stick":{"needs":{"wood":1},"yield":3},
	"plank":{"needs":{"wood":2},"yield":2},
	"axe":{"needs":{"stick":2,"stone":2,"fiber":1},"category":"Herramientas"},
	"pickaxe":{"needs":{"stick":2,"stone":3,"fiber":2},"category":"Herramientas"},
	"bandage":{"needs":{"fiber":3}},
	"fire":{"needs":{"wood":2,"stone":3},"category":"Construcción","detail":"Calor, luz y cocina al aire libre"},
	"floor":{"needs":{"plank":3,"stick":2},"category":"Construcción","detail":"Plataforma con anclajes para ampliar el campamento"},
	"wall":{"needs":{"plank":2,"stick":2},"category":"Construcción","detail":"Cierra bordes y admite un segundo muro"},
	"shelter":{"needs":{"plank":4,"fiber":4},"category":"Construcción","detail":"Resguarda del viento frío y la lluvia"},
	"bench":{"needs":{"plank":3,"stick":3,"fiber":2},"category":"Construcción","detail":"Desbloquea recetas de carpintería y herrería"},
	"iron_axe":{"needs":{"ore":3,"stick":2,"fiber":2},"bench":true,"category":"Herramientas"},
	"cooked_meat":{"needs":{"raw_meat":1},"hearth":true,"category":"Cocina"},
	"berry_stew":{"needs":{"berries":3},"hearth":true,"category":"Cocina","detail":"Alimenta, hidrata y da calor"},
	"sawn_plank":{"needs":{"wood":2},"bench":true,"yield":4,"output":"plank","detail":"Aprovecha mejor la madera"}
}
