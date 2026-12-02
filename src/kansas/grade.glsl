    float lightSlot=exp(-pow(abs(rd.y-.012)*8.,1.35))*smoothstep(-.3,.9,dot(rd,normalize(vec3(-.67,.08,.85))));
    bg*=vec3(.983,1.005,.992);
    bg+=vec3(.018,.021,.002)*lightSlot;
    bg=(bg-.39)*1.09+.39;
