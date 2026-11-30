Hw = {}
Hw.__index = Hw


-- -------------------------------------------------------------------------
-- deps

local paramutils = include('librarian/lib/paramutils')
local midiutil   = include('librarian/lib/midiutil')
local nbutils    = include('librarian/lib/nbutils')
local hwutils    = include('librarian/lib/hwutils')


-- -------------------------------------------------------------------------
-- API - constructor

function Hw.new(def, MOD_STATE, id, count, midi_device, ch, nb)
  local hw = setmetatable(def, Hw)

  hw.MOD_STATE = MOD_STATE

  if not hw.display_name then
    hw.display_name = hw.kind
  end

  if not hw.shorthand then
    hw.shorthand = hw.kind
  end

  if ch then
    hw.ch = ch
  elseif not hw.ch then
    hw.ch = 1
  end

  -- had default hw device name, typically USB midi devices
  if hw.midi_device and midi_device == midiutil.MIDI_DEV_ALL then
    -- pass
  else
    hw.midi_device = midi_device
  end

  hw.child_hw = {}

  hw.id = id
  hw.fqid = hw.shorthand.."_"..id
  if count > 1 then
    hw.display_name = hw.display_name.." #"..id
  end

  if hw.plays_notes then
    hw.nb = true
    if nb ~= nil and not nb then
      hw.nb = false
    end
  end

  hw.param_props = {}
  hw.param_list = {}
  hw.params = hw.params or {}
  for _, p in pairs(hw.params) do
    hw.param_props[p.name] = p
    table.insert(hw.param_list, p.name)
  end

  return hw
end

-- ------------------------------------------------------------------------
-- API - conf params

function Hw.is_valid_ch(ch)
  return math.type(ch) == 'integer' and ch >= 1 and ch <= 16
end

-- NB: called with the whole `params` dict of the conf file
-- params are set in a deterministic order: `midi_device`, then in the order of `PARAMS`, then any unknown ones (sorted)
-- so a model can rely on its `PARAMS` order when some params depend on others
-- override for cross-params validation (calling this implem to set the params)
-- returns a list of `{ k = <param>, v = <value>, err = <msg> }` for the params that couldn't be set
function Hw:set_hw_params(conf_params)
  local ordered = { 'midi_device' }
  for _, k in ipairs(self.PARAMS or {}) do
    table.insert(ordered, k)
  end

  local is_ordered = {}
  for _, k in ipairs(ordered) do
    is_ordered[k] = true
  end

  local unknown = {}
  for k, _ in pairs(conf_params) do
    if not is_ordered[k] then
      table.insert(unknown, k)
    end
  end
  table.sort(unknown, function(a, b) return tostring(a) < tostring(b) end)
  for _, k in ipairs(unknown) do
    table.insert(ordered, k)
  end

  local errs = {}
  for _, k in ipairs(ordered) do
    local v = conf_params[k]
    if v ~= nil then
      local ok, err = self:set_hw_param(k, v)
      if not ok then
        table.insert(errs, { k = k, v = v, err = err or "invalid value" })
      end
    end
  end
  return errs
end

-- NB: called by `Hw:set_hw_params` for each entry of `params` in the conf file
-- override to validate / apply side effects (e.g. update child hw)
-- returns `true` on success, or `false, err` otherwise
function Hw:set_hw_param(k, v)
  if k ~= 'midi_device' and not tab.contains(self.PARAMS or {}, k) then
    return false, "unsupported param"
  end
  -- NB: children read `midi_device` from their parent, nothing to propagate
  self[k] = v
  return true
end


-- ------------------------------------------------------------------------
-- API - child hw (sub-hw, e.g. voices / timbres on their own midi channel)

-- NB: children inherit from their parent (see `hwutils.cloned`)
-- and have their own `fqid`, suffixed with `_<suffix>`
function Hw:add_child(suffix, ch)
  local child = hwutils.cloned(self)
  child.fqid = self.fqid .. '_' .. suffix
  if ch ~= nil then
    child.ch = ch
  end
  table.insert(self.child_hw, child)
  return child
end

local PARAM_MAP_NAMES = {
  'cc_param_map', 'cc14_param_map', 'rpn_param_map', 'nrpn_param_map'
}

-- true if `ch` is the primary channel, or one of any child hw,
-- or if any param is registered on `ch` (e.g. w/ `pp.ch`)
function Hw:listens_on_ch(ch)
  if ch == self.ch then
    return true
  end
  for _, child in ipairs(self.child_hw) do
    if child:listens_on_ch(ch) then
      return true
    end
  end
  -- NB: param maps are held by the top-level hw, children only inherit them
  if not self.parent then
    for _, map_name in ipairs(PARAM_MAP_NAMES) do
      local m = self[map_name]
      if m and m[ch] then
        return true
      end
    end
  end
  return false
end


-- ------------------------------------------------------------------------
-- API - norns-assignable params

function Hw:get_nb_params()
  local count = #self.params
  if self.pgm_count or self.pgm_list then
    count = count + 1
  end
  return count
end

function Hw:register_params()
  local supports_pgm_change = false
  if self.pgm_list then
    params:add_option(self.fqid .. '_pgm', "Program", self.pgm_list)
    supports_pgm_change = true
  elseif self.pgm_count then
    params:add{ type = "number", id = self.fqid .. '_pgm', name = "Program",
                min = 1, max = self.pgm_count }
    supports_pgm_change = true
  end
  if supports_pgm_change then
    params:set_action(self.fqid .. '_pgm',
                      function(pgm_id)
                        -- NB: the norns param is 1-based, the device value 0-based
                        midiutil.send_pgm_change(self.midi_device, self.ch, pgm_id - 1)
                        self.pgm = pgm_id
    end)
  end

  paramutils.add_params(self, self.param_props, self.param_list)
end


-- ------------------------------------------------------------------------
-- API - NB

function Hw:register_nb_players()
  if self.nb then
    nbutils.register_player(self)
  end
end


-- -------------------------------------------------------------------------

return Hw
