    float overcast=smoothstep(0.,20.,t)*smoothstep(.025,.47,rd.y);
    cloud*=mix(vec3(1.),vec3(.84,.885,.905),overcast);
