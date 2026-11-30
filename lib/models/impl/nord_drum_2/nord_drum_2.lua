
local nd2 = {}


-- ------------------------------------------------------------------------
-- deps

local midiutil = include('librarian/lib/midiutil')
local nd2_fmt = include('librarian/lib/models/impl/nord_drum_2/fmt')
local nd2_sysex = include('librarian/lib/models/impl/nord_drum_2/sysex')
-- NB: both live in `sysex.lua`, as the `pgm_layout` and `saved_to_mem` sections
local pgm_layout = nd2_sysex.pgm_layout
local saved_to_mem = nd2_sysex.saved_to_mem

include('librarian/lib/core')


-- ------------------------------------------------------------------------
-- consts

-- NB: goes only up to 4095 (instead of 16383)
nd2.CC14_RESOLUTION = 4095



-- ------------------------------------------------------------------------
-- banks

nd2.NB_BANKS = 8
nd2.NB_PGM_PER_BANK = 50

function nd2.make_pgm_list()
  local pgm_list = {}
  for b=1,nd2.NB_BANKS do
    for pgm=1,nd2.NB_PGM_PER_BANK do
      table.insert(pgm_list, 'P'..b..'.'..pgm)
    end
  end
  return pgm_list
end

-- NB: `pgm_id` is the index in `nd2.make_pgm_list()`, all of those are 1-based
function nd2.pgm_id_to_bank_pgm(pgm_id)
  return math.floor((pgm_id - 1) / nd2.NB_PGM_PER_BANK) + 1, mod1(pgm_id, nd2.NB_PGM_PER_BANK)
end

function nd2.bank_pgm_to_pgm_id(bank, pgm)
  return (bank - 1) * nd2.NB_PGM_PER_BANK + pgm
end


-- ------------------------------------------------------------------------
-- global params

nd2.GLOBAL_PARAMS = {
  'bank',
  'voice',
}

nd2.GLOBAL_PARAM_PROPS = {
  bank = {
    disp = "Bank Select",
    cc14 = {0, 32},
    max = nd2.CC14_RESOLUTION,
  },
  voice = {
    disp = "Channel Focus",
    cc = 70,
  },
}


-- ------------------------------------------------------------------------
-- voice params

nd2.NB_VOICES = 6

-- NB: values of the `voice` focus CC, for voices 1-6
-- (they're `util.round((v - 1) * 127 / (nd2.NB_VOICES - 1))`)
nd2.VOICE_FOCUS_CC_VALS = {0, 26, 51, 77, 102, 127}

nd2.VOICE_FOCUS_CC_VAL_TO_VOICE = {}
for v, cc_val in ipairs(nd2.VOICE_FOCUS_CC_VALS) do
  nd2.VOICE_FOCUS_CC_VAL_TO_VOICE[cc_val] = v
end

-- NB: can seem redundant w/ `nd2.VOICE_PARAM_PROPS`, this is just the display order of params (as maps don't preserve order)
nd2.VOICE_PARAMS = {
  -- global
  'level',
  'pan',

  -- noise OSC
  "noise_filter_type",
  "noise_filter_freq",

  "noise_filter_eg",
  "noise_filter_q",

  "noise_amp_eg_a_mode",
  "noise_amp_eg_a",

  "noise_amp_eg_d_type",
  "noise_amp_eg_d",
  "noise_amp_eg_d_lo",

  -- tone OSC
  "tone_wave",
  "tone_spectra",

  "tone_timbre",
  "tone_timbre_eg",
  "tone_timbre_eg_d",

  "tone_pitch",
  "tone_bend",
  "tone_bend_time",

  "tone_punch",
  "tone_amp_eg_d_type",
  "tone_amp_eg_d",
  "tone_amp_eg_d_low",

  -- click OSC
  "click_type",
  "click_level",

  -- mixer
  "mixer_balance",

  -- fx
  "fx_dist_type",
  "fx_dist",

  "fx_eq_freq",
  "fx_eq_gain",

  "fx_echo",
  "fx_echo_fdbk",
  "fx_echo_bpm",
}

nd2.VOICE_PARAM_PROPS = {
  -- global
  level = {
    disp = "Level",
    cc = 7,
  },
  pan = {
    disp = "Pan",
    cc = 10,
    fmt = nd2_fmt.format_balance,
  },

  -- noise OSC
  noise_filter_type = {
    disp = "Noise Filter Type",
    cc = 15,
    opts = nd2_fmt.NOISE_FILTER_TYPES,
    outfn = function(v)
      return nd2_fmt.NOISE_FILTER_TYPES_CC_VALS[nd2_fmt.NOISE_FILTER_TYPES[v]]
    end,
  },
  noise_filter_freq = {
    disp = "Noise Filter Frequency",
    cc = 14,
  },
  noise_filter_eg = {
    disp = "Noise Filter Envelope",
    cc = 16,
    -- FIXME: glitchy around 0
    fmt = nd2_fmt.format_50_bp,
  },
  noise_filter_q = {
    disp = "Noise Filter Resonance",
    cc = 17,
    fmt = nd2_fmt.format_20,
  },
  noise_amp_eg_a = {
    disp = "Noise Attack/Rate",
    cc = 18,
  },
  noise_amp_eg_a_mode = {
    disp = "Noise Atk Mode",
    cc = 19,
    opts = nd2_fmt.NOISE_ATTACK_MODES,
    outfn = function(v)
      return util.round(util.linlin(1, #nd2_fmt.NOISE_ATTACK_MODES, 0, 127, v))
    end,
  },
  noise_amp_eg_d_type = {
    disp = "Noise Decay Type",
    cc = 20,
    opts = {'Exp.', 'Lin.', 'Gate'},
    outfn = function(v)
      return util.round(util.linlin(1, 3, 0, 127, v))
    end,
  },
  noise_amp_eg_d = {
    disp = "Noise Decay",
    cc = 21,
  },
  noise_amp_eg_d_lo = {
    disp = "Noise Decay Lo",
    cc = 22,
    fmt = nd2_fmt.format_basic_clamped,
  },

  -- tone OSC
  tone_wave = {
    disp = "Tone Wave",
    cc = 46,
    opts = nd2_fmt.TONE_WAVES,
    outfn = function(v)
      return nd2_fmt.TONE_WAVES_CC_VALS[nd2_fmt.TONE_WAVES[v]]
    end,
  },
  tone_spectra = {
    disp = "Tone Spectra",
    cc = 30,
    fmt = nd2_fmt.format_99,
  },
  tone_pitch = {
    disp = "Tone Pitch",
    cc14 = {63, 31},
    max = nd2.CC14_RESOLUTION,
    cs = controlspec.def{
      min = 0.0,
      max = 127.5,
      warp = 'lin',
      step = 0.5,
      units = 'hz',
      -- quantum = 0.5,
      wrap = false,
    },
    outfn = function(v)
      if math.floor(v) == v then
        return v
      end

      -- NB: that's how the nd2 serializes the 0.5 steps
      -- essentially adding 1000000 0000000
      local half_step = 64 << 7
      return math.floor(v) + half_step
    end,
    -- NB: inverse of `outfn`
    infn = function(v)
      local half_step = ((v >> 7) & 64) ~= 0
      return (v & 127) + (half_step and 0.5 or 0)
    end,
    -- NB: the dump stores the pitch in half steps
    from_stored = function(stored)
      return stored / 2
    end,
  },
  tone_timbre_eg_d = {
    disp = "Tone Timbre Decay",
    cc = 47,
  },
  -- REVIEW: maybe rename into `tone_amp_eg_a_type` ?
  tone_punch = {
    disp = "Tone Punch",
    cc = 48,
    fmt = nd2_fmt.format_5,
  },
  tone_amp_eg_d_type = {
    disp = "Tone Decay Type",
    cc = 49,
    opts = {'Exp.', 'Lin.'},
    outfn = function(v)
      return ( (v == 1) and 0 or 127 )
    end,
  },
  tone_amp_eg_d = {
    disp = "Tone Decay",
    cc = 50,
  },
  tone_amp_eg_d_low = {
    disp = "Tone Decay Lo",
    cc = 51,
    fmt = nd2_fmt.format_basic_clamped,
  },
  tone_timbre = {
    disp = "Tone Timbre",
    cc = 52,
  },
  -- REVIEW: give better name
  tone_timbre_eg = {
    disp = "Tone Timb Envelope",
    cc = 53,
  },
  tone_bend = {
    disp = "Tone Bend Amount",
    cc = 54,
    fmt = nd2_fmt.format_50_bp,
  },
  tone_bend_time = {
    disp = "Tone Bend Time",
    cc = 55,
  },

  -- click OSC
  click_level = {
    disp = "Click Level",
    cc = 56,
  },
  click_type = {
    disp = "Click Type",
    cc = 57,
    opts = nd2_fmt.CLICK_TYPES,
    outfn = function(v)
      return nd2_fmt.CLICK_TYPES_CC_VALS[nd2_fmt.CLICK_TYPES[v]]
    end,
  },

  -- mixer
  mixer_balance = {
    -- disp = "Mix Balance",
    disp = "Mix Tone/Noise",
    cc = 58,
    fmt = nd2_fmt.format_balance,
  },

  -- fx - dist
  fx_dist = {
    disp = "Dist Amount",
    cc = 23,
  },
  fx_dist_type = {
    disp = "Dist Type",
    cc = 24,
    opts = nd2_fmt.DIST_TYPES,
    outfn = function(v)
      return nd2_fmt.DIST_TYPES_CC_VALS[nd2_fmt.DIST_TYPES[v]]
    end,
  },
  -- fx - eq
  fx_eq_freq = {
    disp = "EQ Frequency",
    cc = 25,
    fmt = nd2_fmt.format_eq_freq,
  },
  fx_eq_gain = {
    disp = "EQ Gain",
    cc = 26,
    fmt = nd2_fmt.format_24_bp,
  },
  -- fx - echo
  fx_echo_fdbk = {
    disp = "Echo Feedback",
    cc = 27,
    fmt = nd2_fmt.format_echo_fdbk,
  },
  fx_echo = {
    disp = "Echo Amount",
    cc = 28,
    fmt = nd2_fmt.format_20,
  },
  fx_echo_bpm = {
    disp = "Echo BPM",
    -- NB: this one is extra weird
    -- the nd2 sends the LSB (CC #61) first, and applies the value when it gets the MSB (CC #29)
    -- so, like for `tone_pitch`, this is in the order of arrival, w/ the halves swapped in `outfn` / `infn`
    -- the value is `(bpm - 30) << 4`: the 4 lowest bits (fractions of a bpm) are always 0, except for tap tempo
    cc14 = {61, 29},
    min = 30,
    max = 600,
    fmt = nd2_fmt.format_bpm,
    outfn = function(bpm)
      local v = bpm - 30
      return (((v & 7) << 4) << 7) | (v >> 3)
    end,
    infn = function(v)
      local lsb, msb = v >> 7, v & 127
      return ((msb << 3) | (lsb >> 4)) + 30
    end,
    from_stored = function(stored)
      return stored + 30
    end,
  },
}

-- NB: `infn` is the inverse of `outfn`: converts a received midi value into a norns param value
-- for `opts` params, it picks the option whose midi value is the closest to the received one
local function opts_infn(opts, outfn)
  return function(midi_v)
    local best_i, best_dist = 1, math.huge
    for i=1,#opts do
      local dist = math.abs(outfn(i) - midi_v)
      if dist < best_dist then
        best_i, best_dist = i, dist
      end
    end
    return best_i
  end
end

for _, pp in pairs(nd2.VOICE_PARAM_PROPS) do
  if pp.opts and pp.outfn and not pp.infn then
    pp.infn = opts_infn(pp.opts, pp.outfn)
  end
end


-- ------------------------------------------------------------------------
-- pgm dumps

-- NB: the decays and the bend time are not stored the same way in the saved dump of a program and in memory
-- (which is what the nd2 displays), they go through a curve (see `saved_to_mem`)
local SAVED_CURVES = {
  noise_amp_eg_d = 'decay',
  tone_amp_eg_d = 'decay',
  noise_amp_eg_d_lo = 'lo',
  tone_amp_eg_d_low = 'lo',
  tone_bend_time = 'bend',
}

-- NB: the raw values of a voice in the saved dump of a program -> what they'd be in memory
-- the ones we can't tell are not in the result
function nd2.saved_to_memory(stored)
  local mem = {}
  for p, val in pairs(stored) do
    local curve = saved_to_mem[SAVED_CURVES[p]]
    mem[p] = curve and curve[val + 1] or val
  end

  -- the timbre decay depends on the wave: it's the same in both for the first ones, follows the decay curve for the
  -- last ones, and a 3rd curve for the 2 in between (C1, C2) that we know too little about
  local wave = stored.tone_wave
  if wave >= saved_to_mem.first_wave_with_decay_timbre then
    mem.tone_timbre_eg_d = saved_to_mem.decay[stored.tone_timbre_eg_d + 1] or stored.tone_timbre_eg_d
  elseif wave >= 21 then
    mem.tone_timbre_eg_d = nil
  end

  -- the saved dumps have PH click types (18 to 26) that show as C ones in memory (19 -> 28), at least in the few
  -- cases we know of, not enough to tell if that's always the case
  if stored.click_type >= 18 and stored.click_type <= 26 then
    mem.click_type = nil
  end

  return mem
end

-- NB: the norns value of a param, from its raw value in a pgm dump (see `pgm_layout`)
-- the nd2 splits the range of a CC into `n` buckets (one per raw value) and sends `ceil(stored * 127 / (n - 1))`
-- for a raw value, so we go through the CC to get what we'd have received (e.g. the closest option for `opts` params)
function nd2.norns_value_from_stored(p, stored)
  local pp = nd2.VOICE_PARAM_PROPS[p]
  if pp.from_stored then
    return pp.from_stored(stored)
  end

  local n = pgm_layout.fields[p].n
  local cc = 0
  if n > 1 then
    cc = math.min(127, math.ceil(stored * 127 / (n - 1)))
  end

  if pp.infn then
    return pp.infn(cc)
  end
  return cc
end


-- ------------------------------------------------------------------------

return nd2
