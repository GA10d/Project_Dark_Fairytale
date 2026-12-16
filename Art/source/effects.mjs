export const terrain=[
 ['func _fire() -> Node3D:', 'const Atmosphere = preload("res://night/phenomena.gd")\n\nfunc _fire() -> Node3D:'],
 [/var scorch :=[\s\S]*?n.add_child\(big\)/,`Atmosphere.campfire(n)`],
 ['l.light_energy = 2.2; l.omni_range = 3.2','l.light_energy = 1.08; l.omni_range = 2.45'],
 ['l.shadow_enabled = true','l.shadow_enabled = false'],
 ['randf_range(1.5, 3.0)','randf_range(.72, 1.28)'],
 ['Color(0.45, 0.75, 0.2, 0.36)','Color(0.58, 0.69, 0.15, 0.34)'],
 ['FX.gas(col, 14, Vector3(0.42, 0.25, 0.42), 1.0','FX.gas(col, 13, Vector3(0.33, 0.12, 0.33), .86'],
 ['g.position.y = 0.35', 'g.position.y = 0.165'],
 ['puffs.position.y = 1.75','puffs.position.y = 1.49'],
 ['"col", col)', '"col", col)\n\t\tm.set_shader_parameter("selected",layer=="sel")'],
 ['labels[layer].append(node)','labels[layer].append(node)\n\tAtmosphere.annotate.call_deferred(layer, node)'],
 ['var w := 0.045','var w := 0.049'],
 ['Color(0.28, 0.42, 0.14)','Color(0.44, 0.61, 0.32)'],
 ['Color(0.45, 0.58, 0.2)','Color(0.65, 0.71, 0.36)']
]
export const effects={
 dissolve:[['ALBEDO = albedo.rgb;', 'ALBEDO = albedo.rgb*mix(vec3(.098,.07,.126),vec3(1.),smoothstep(.0,.17,v));'],['0.08, v)) * 6.0','0.059, v)) * 3.7']],
 grass:[['ALBEDO = c;', 'ALBEDO = c * vec3(1.04,.85,1.24);'],['EMISSION = vec3','EMISSION = c*.29*(1.-burn) + vec3']],
 soft_particle:[['ALBEDO = tint.rgb * COLOR.rgb * (1.0 + emission);',`float band = floor(clamp(1.1-d,.0,1.)*5.)*.2;
	ALBEDO = tint.rgb * COLOR.rgb * (.61+band*.67 + emission*.45) + vec3(.035,.043,.038)*band;`]],
 fire:[['blend_add','blend_mix'],['ALBEDO = c * COLOR.rgb * intensity * m;','ALBEDO = c * COLOR.rgb * intensity * .81;'],['ALPHA = clamp(m, 0.0, 1.0);','ALPHA = smoothstep(.13,.33,m)*fade;']],
 wing:[['vec3 deep = vec3(0.55, 0.04, 0.01);','vec3 deep = vec3(0.46, 0.018, 0.005);'], ['ALBEDO = c * m * intensity;',`float spot = abs(along-.67)*8. + across*1.35;
	c = mix(c, vec3(1.,.61,.21),.75*(1.-smoothstep(.07,.16,abs(spot-.77))));
	c *= .17+.83*smoothstep(.4,.61,spot);
	ALBEDO = c * m * intensity*.77;`]],
 shield:[[/float sweep = [\s\S]*?\* strength;/,`float sweep = 1.-smoothstep(.01,.11,abs(fract(UV.y-TIME*.32)-.5));
	float stitch = smoothstep(.27,.39,abs(g.x+g.y-.5));
	ALBEDO = col.rgb * (fres*(.56+.44*hex)+stitch*.041+sweep*.125+hit*.92) * strength;`]],
 membrane:[['float cracks = smoothstep(0.5 - crack * 0.12, 0.5, n2) * (1.0 - smoothstep(0.5, 0.5 + crack * 0.12, n2)) * step(0.01, crack);','float cracks = (1.-smoothstep(.001,.004+crack*.072,abs(n2-.5)))*step(.01,crack);'],['veins * 1.5 + fres * 1.2 + pulse * 1.5','veins * .84 + fres * .96 + pulse * 1.25'],['cracks * 8.0','cracks * 4.8']]
}
