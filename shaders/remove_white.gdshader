shader_type canvas_item;

// Агрессивное удаление клетчатого фона из JPEG спрайтов
// Клетчатый фон = чередование белого и серого с JPEG-артефактами
uniform float threshold : hint_range(0.0, 1.0) = 0.42;
uniform float softness : hint_range(0.0, 0.5) = 0.12;

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    
    float brightness = (tex.r + tex.g + tex.b) / 3.0;
    
    // Насыщенность (цветность)
    float max_c = max(tex.r, max(tex.g, tex.b));
    float min_c = min(tex.r, min(tex.g, tex.b));
    float saturation = (max_c - min_c) / (max_c + 0.001);
    
    float alpha = tex.a;
    
    // Удаляем: яркие ненасыщенные пиксели (белые квадраты клетки)
    if (brightness > threshold && saturation < 0.3) {
        float fade = smoothstep(threshold, threshold + softness, brightness);
        float sat_fade = smoothstep(0.3, 0.08, saturation);
        alpha *= 1.0 - (fade * sat_fade);
    }
    
    // Удаляем: средне-серые ненасыщенные пиксели (серые квадраты клетки)
    if (saturation < 0.12 && brightness > 0.38 && brightness <= threshold) {
        float gray_kill = smoothstep(0.12, 0.04, saturation);
        float range = smoothstep(0.38, 0.42, brightness);
        alpha *= 1.0 - (gray_kill * range * 0.9);
    }
    
    // JPEG-артефакты на границе: слегка цветные но очень светлые
    if (brightness > 0.6 && saturation < 0.18 && saturation > 0.05) {
        float artifact = smoothstep(0.6, 0.75, brightness) * smoothstep(0.18, 0.08, saturation);
        alpha *= 1.0 - artifact * 0.85;
    }
    
    COLOR = vec4(tex.rgb, alpha);
}
