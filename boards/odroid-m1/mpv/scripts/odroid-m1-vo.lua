-- SPDX-License-Identifier: MIT
-- ODROID-M1: vo=dmabuf-wayland only shows frames rkvdec/hantro decode to 8-bit NV12
-- (KWin cannot import NV15, and it has no path for software frames). Other video
-- goes to gpu-next for that file only (file-local option).
-- 1. codecs the hardware never decodes: switch before the VO starts;
-- 2. 10-bit H.264/HEVC/VP9 (profile unknown before decoding): dmabuf-wayland
--    fails to start, so the file is played once more with gpu-next and software
--    decoding (gpu-next cannot import 10-bit hardware frames either).
local hw_codecs = { h264 = true, hevc = true, vp9 = true, vp8 = true }

local function dmabuf_vo()
    return mp.get_property("vo", ""):match("^dmabuf%-wayland") ~= nil
end

-- At on_preloaded no track is selected yet: guess the one vid will pick.
local function video_codec()
    local vid = mp.get_property_number("vid")
    local first, default
    for i = 0, mp.get_property_number("track-list/count", 0) - 1 do
        local t = "track-list/" .. i .. "/"
        if mp.get_property(t .. "type") == "video" and not mp.get_property_bool(t .. "image", false) then
            local c = mp.get_property(t .. "codec", "")
            if vid and mp.get_property_number(t .. "id") == vid then return c end
            first = first or c
            if not default and mp.get_property_bool(t .. "default", false) then default = c end
        end
    end
    return default or first
end

local path, retry = nil, nil

mp.add_hook("on_preloaded", 50, function()
    path = mp.get_property("path")  -- no longer readable at end-file
    if not dmabuf_vo() then return end
    local codec = video_codec()
    if codec and not hw_codecs[codec] then
        mp.msg.info(codec .. ": no hardware decoder, using gpu-next")
        mp.set_property("file-local-options/vo", "gpu-next")
    end
end)

mp.register_event("start-file", function() path = nil end)

-- The retry entry runs with vo=gpu-next, so it can never trigger another retry.
mp.register_event("end-file", function(e)
    if e.reason == "error" and e.error == "video output initialization failed"
        and path and dmabuf_vo() then
        retry = path
    end
end)

mp.add_hook("on_after_end_file", 50, function()
    if not retry then return end
    mp.msg.info("dmabuf-wayland failed, playing again with gpu-next + software decoding")
    mp.commandv("loadfile", retry, "insert-next", -1, "vo=gpu-next,hwdec=no")
    retry = nil
end)
