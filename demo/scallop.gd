extends RefCounted

## Exterior valve growing radially from the hinge. UV.y is growth from hinge to lip.
static func mesh() -> ArrayMesh:
	const RINGS := 44
	const SECTORS := 170
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in RINGS+1:
		var t := lerpf(0.018,1.0,float(r)/RINGS)
		for j in SECTORS+1:
			var u := float(j)/SECTORS
			var a := lerpf(-1.30,1.40,u)
			var rib := (0.5+0.5*cos(49.0*a+0.32*sin(5.0*a)+0.19*sin(t*8.0+a)))**1.7
			var edge := 0.086*(0.40+0.60*cos(a*0.97))
			edge *= 1.0+0.022*rib+0.012*sin(11.0*a)+0.008*sin(31.0*a)
			var radius := t*edge
			var x := radius*sin(a)
			var z := radius*cos(a)-0.042
			var dome := 0.021*(sin(PI*pow(t,0.73))**0.78)*(0.40+0.60*cos(a))
			var y := dome+0.0036*sqrt(t)*rib+0.00046*sin(84.0*t+2.2*sin(a))
			st.set_uv(Vector2(u,t))
			st.add_vertex(Vector3(x,y,z))
	for r in RINGS:
		for j in SECTORS:
			var i := r*(SECTORS+1)+j
			for k in [i,i+1,i+SECTORS+2,i,i+SECTORS+2,i+SECTORS+1]:
				st.add_index(k)
	st.generate_normals()
	return st.commit()
