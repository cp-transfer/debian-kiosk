function screen_width()
    return conky_window.width
end

function screen_height()
    return conky_window.height
end

function width_pct(pct)
    return math.floor(conky_window.width * pct / 100)
end

function height_pct(pct)
    return math.floor(conky_window.height * pct / 100)
end
