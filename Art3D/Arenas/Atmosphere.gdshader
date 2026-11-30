shader_type sky;
uniform int theme = 0;
uniform vec3 ambient_color : source_color = vec3(.08,.11,.19);
float hash(vec2 p) { return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453); }
float clouds(vec2 p) {
	float broad=sin(p.x*.74+sin(p.y*.81)*1.4);
	float medium=sin(p.y*1.37+sin(p.x*.67)*1.1);
	float fine=sin(p.x*3.1+p.y*2.4+sin(p.y*1.7));
	return clamp(.5+broad*.24+medium*.16+fine*.055,0.,1.);
}
void sky() {
	if (AT_CUBEMAP_PASS) { COLOR=ambient_color; }
	else {
		vec2 p=EYEDIR.xz/(abs(EYEDIR.y)+.45);
		float cloud=clouds(p*3.6);
		vec3 result=ambient_color;
		if (theme==0 || theme==2) {
			result=mix(vec3(.005,.010,.032),vec3(.025,.021,.080),cloud);
			float nebula=pow(max(0.,cloud-.35)*1.6,2.);
			result+=vec3(.025,.012,.06)*nebula;
			vec2 stars=p*210.;
			float star=step(.994,hash(floor(stars)))*(1.-smoothstep(.02,.17,length(fract(stars)-.5)));
			result+=vec3(.45,.57,.82)*star;
			if (theme==2) result=mix(result,vec3(.010,.033,.040),.38);
		} else if (theme==3) {
			result=mix(vec3(.025,.075,.16),vec3(.07,.19,.27),cloud);
			float aurora=pow(.5+.5*sin(p.x*8.+cloud*6.+p.y*2.),9.);
			result+=vec3(.025,.13,.09)*aurora;
		} else if (theme==4) {
			result=mix(vec3(.17,.36,.56),vec3(.56,.65,.67),smoothstep(.42,.76,cloud));
		} else if (theme==5) {
			result=mix(vec3(.013,.035,.065),vec3(.09,.15,.20),smoothstep(.30,.75,cloud));
		} else {result=mix(vec3(.015,.012,.018),vec3(.065,.040,.035),cloud);}
		COLOR=result;
	}
}
