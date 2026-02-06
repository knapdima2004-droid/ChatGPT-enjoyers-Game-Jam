shader_type canvas_item;

uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float scanline_speed : hint_range(0.0, 10.0) = 3.0;
uniform float noise_amount : hint_range(0.0, 1.0) = 0.3;

float random(vec2 uv) {
    return fract(sin(dot(uv, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
    vec2 uv = UV;
    vec4 color = texture(TEXTURE, uv);
    
    if (intensity > 0.01) {
        // Горизонтальное смещение
        float shift = intensity * 0.02 * sin(TIME * 20.0 + uv.y * 50.0);
        color.r = texture(TEXTURE, vec2(uv.x + shift, uv.y)).r;
        color.b = texture(TEXTURE, vec2(uv.x - shift, uv.y)).b;
        
        // Скан-линии
        float scanline = sin(uv.y * 800.0 + TIME * scanline_speed) * 0.5 + 0.5;
        color.rgb -= scanline * intensity * 0.15;
        
        // Шум
        float noise = random(uv + TIME) * noise_amount * intensity;
        color.rgb += noise - noise_amount * intensity * 0.5;
        
        // Случайные полосы
        if (random(vec2(TIME * 0.1, floor(uv.y * 20.0))) > 1.0 - intensity * 0.3) {
            uv.x += intensity * 0.05 * (random(vec2(TIME, uv.y)) - 0.5);
            color = texture(TEXTURE, uv);
        }
    }
    
    COLOR = color;
}
