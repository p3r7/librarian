
local paramutils = {}


-- ------------------------------------------------------------------------
--deps

local binutils = include('librarian/lib/binutils')
local midiutil = include('librarian/lib/midiutil')

include('librarian/lib/core')


-- ------------------------------------------------------------------------
-- utils

-- NB: same as `hwutils.og`, copied here to prevent circular dep
local function actual_hw(hw)
  local og = hw
  while og.parent do
    og = og.parent
  end
  return og
end


-- ------------------------------------------------------------------------

-- NB: generic param set action, assuming that the device instance `o` only has 1 voice
-- for devices w/ more than a voice, you'd need to redefine/wrap this
-- see `lib/models/nord_drum_2.lua` for an example
function paramutils.set(hw, p, pp, val)
  local og_hw = actual_hw(hw)

  if og_hw.inhibit_midi then
    return
  end

  local ch = hw.ch
  if pp.ch then
    ch = pp.ch
  end

  if pp.outfn then
    val = pp.outfn(val)
  end

  if pp.cc then
    if og_hw.debug then
      print("-> CC - " .. hw.fqid .. " - #" .. pp.cc .. " - " .. val .. " - " .. p)
    end
    midiutil.send_cc(hw.midi_device, hw.ch, pp.cc, val)
    return
  end

  if pp.cc14 then
    midiutil.send_cc14(hw.midi_device, hw.ch, pp.cc14, val)
    return
  end

  if pp.nrpn then
    midiutil.send_nrpn(hw.midi_device, hw.ch, pp.nrpn, val)
    return
  end
end

-- NB: maps are keyed by `ch` then by cc / cc14 / rpn / nrpn id, and point to:
--   { p = <param>, p_id = <norns param id>, pp = <param props>, hw = <(sub-)hw it was registered on> }
-- if several params share the same ch + id (e.g. the 2 timbres of the MS2000), the last registered wins
-- and it's up to the hw to disambiguate
local function register_in_map(og_hw, map_name, ch, id, entry)
  og_hw[map_name] = og_hw[map_name] or {}
  og_hw[map_name][ch] = og_hw[map_name][ch] or {}
  og_hw[map_name][ch][id] = entry
end

function paramutils.add_param(hw, paramprops, p,
                              action)
  local og_hw = actual_hw(hw)

  local p_id = hw.fqid..'_'..p

  local pp = paramprops[p]
  if not pp then
    print("librarian - warn - failed to add param, unknown: "..p)
    return
  end

  og_hw.param_props_map = og_hw.param_props_map or {}
  og_hw.param_props_map[p] = og_hw.param_props_map[p] or pp

  og_hw.param_map = og_hw.param_map or {}
  og_hw.param_map[p_id] = pp
  if hw.parent then
    hw.param_map = og_hw.param_map or {}
    hw.param_map[p_id] = pp
  end

  if not action then
    if pp.action then
      action = pp.action
    else
      action = paramutils.set
    end
  end

  local p_name = paramutils.display_name(paramprops, p)

  local fmt = pp.fmt
  if pp.fmt == nil and hw.default_fmt then
    fmt = hw.default_fmt
  end

  local map_ch = pp.ch or hw.ch
  local map_entry = { p = p, p_id = p_id, pp = pp, hw = hw }
  if pp.cc then
    register_in_map(og_hw, 'cc_param_map', map_ch, pp.cc, map_entry)
  elseif pp.cc14 then
    register_in_map(og_hw, 'cc14_param_map', map_ch, binutils.ensure_14bits_as_val(pp.cc14), map_entry)
  elseif pp.rpn then
    register_in_map(og_hw, 'rpn_param_map', map_ch, binutils.ensure_14bits_as_val(pp.rpn), map_entry)
  elseif pp.nrpn then
    register_in_map(og_hw, 'nrpn_param_map', map_ch, binutils.ensure_14bits_as_val(pp.nrpn), map_entry)
  end

  local hide = false
  if pp.hide then
    hide = true
  end

  local save = true
  if pp.save ~= nil and not pp.save then
    save = false
  end


  -- REVIEW: maybe use controlspecs for everything?

  if pp.opts then
    params:add_option(p_id, p_name, pp.opts, pp.default)
    params:set_action(p_id, function(val)
                        action(hw, p, pp, val)
    end)
    if hide then
      params:hide(p_id)
    end
    params:set_save(p_id, save)
    return p_id
  end

  if pp.cs then
    params:add_control(p_id, p_name, pp.cs, fmt)
    -- NB: only way to set default on a control, unless redefining controlspec
    if pp.default then
      params:set(p_id, pp.default)
    end
    params:set_action(p_id, function(val)
                        action(hw, p, pp, val)
    end)
    if hide then
      params:hide(p_id)
    end
    params:set_save(p_id, save)
    return p_id
  end

  if pp.cc or pp.rpn or pp.nrpn or pp.cc14 then
    local min = 0
    local max = 127
    if pp.rpn or pp.nrpn or pp.cc14 then
      max = 16383 -- 1111111 1111111
    end
    if pp.min then
      min = pp.min
    end
    if pp.max then
      max = pp.max
    end

    params:add{ type = "number", id = p_id, name = p_name,
                min = min, max = max, default = pp.default,
                formatter = fmt }
    params:set_action(p_id, function(val)
                        action(hw, p, pp, val)
    end)
    if hide then
      params:hide(p_id)
    end
    params:set_save(p_id, save)
    return p_id
  end

  -- default to non-editable std number param
  local min = 0
  local max = 127
  if pp.min then
    min = pp.min
  end
  if pp.max then
    max = pp.max
  end
  params:add{ type = "number", id = p_id, name = p_name,
              min = min, max = max, default = pp.default,
              formatter = fmt }
  -- params:set_save(p_id, save)
  -- REVIEW: no action as not editable?

  return p_id
end

function paramutils.add_params(o, p_props_map, p_list,
                               action)
  local added_p_ids = {}
  for _, p in pairs(p_list) do
    local p_id = paramutils.add_param(o, p_props_map, p,
                                      action)
    if p_id then
      table.insert(added_p_ids, p_id)
    end
  end
  return added_p_ids
end


-- ------------------------------------------------------------------------

function paramutils.display_name(paramprops, p)
  local pp = paramprops[p]
  if not pp then
    print("librarian - warn - uknown param "..p)
    return
  end

  if pp.disp then
    return pp.disp
  end

  return snake_to_human(p)
end


-- ------------------------------------------------------------------------

return paramutils
