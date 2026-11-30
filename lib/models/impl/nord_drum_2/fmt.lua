
local nd2_fmt = {}

-- ------------------------------------------------------------------------

-- NB: the nd2 splits the 0-127 range of a CC into `n` equal buckets, one per value of the param
-- (e.g. `n` = 49 for -24..+24): `step = floor(cc * n / 128)`
-- measured from the pgm dumps, it's not `linlin(0, 127, 0, n-1)`, which differs for ~30% of the CCs
local function cc_to_step(cc, n)
  return math.floor(cc * n / 128)
end

local function signed(v)
  if v > 0 then
    return "+"..v
  end
  return v
end

-- NB: 0-40, 20 being the center
function nd2_fmt.format_balance(param)
  local step = cc_to_step(param:get(), 41)

  local noise = 20 - math.max(0, step - 20)
  local tone = 20 - math.max(0, 20 - step)

  return noise .. "-" .. tone
end

function nd2_fmt.format_basic(param)
  return cc_to_step(param:get(), 51)
end

function nd2_fmt.format_5(param)
  return cc_to_step(param:get(), 6)
end

function nd2_fmt.format_20(param)
  return cc_to_step(param:get(), 21)
end

function nd2_fmt.format_50_bp(param)
  return signed(cc_to_step(param:get(), 101) - 50)
end

function nd2_fmt.format_24_bp(param)
  return signed(cc_to_step(param:get(), 49) - 24)
end

function nd2_fmt.format_99(param)
  return cc_to_step(param:get(), 100)
end

-- NB: displays 0-50, but the last CCs map to a 52nd value (the dumps hold 0-51)
function nd2_fmt.format_basic_clamped(param)
  return math.min(50, cc_to_step(param:get(), 52))
end

-- NB: 0-20, then `REP1` to `REP9`
function nd2_fmt.format_echo_fdbk(param)
  local step = cc_to_step(param:get(), 30)
  if step <= 20 then
    return step
  end
  return "REP" .. (step - 20)
end

function nd2_fmt.format_eq_freq(param)
  return nd2_fmt.EQ_FREQS[cc_to_step(param:get(), 51) + 1]
end

function nd2_fmt.format_bpm(param)
  return param:get()
end

function nd2_fmt.format_pitch(param)
  local value = param:get()
  return value
end

nd2_fmt.TONE_WAVE_DESC = {
  A1 = 'sine',
  A2 = 'triangle',
  A3 = 'saw',
  A4 = 'square',
  A5 = 'square hpf',
  A6 = 'pulse',
  r1 = 'RM 1',
  r2 = 'RM 2',
  t1 = 'T-bridge',
  F1 = 'FM 1',
  F2 = 'FM 2',
  F3 = 'FM 3',
  F4 = 'FM 4',
  F5 = 'FM 5',
  F6 = 'FM 6',
  H1 = 'harmonic res 1',
  H2 = 'harmonic res 2',
  H3 = 'harmonic res 3',
  H4 = 'harmonic res 4',
  H5 = 'harmonic res 5',
  H6 = 'harmonic res 6',
  H7 = 'harmonic res 7',
  P1 = 'tuned perc 1',
  P2 = 'tuned perc 2',
  P3 = 'tuned perc 3',
  P4 = 'tuned perc 4',
  d1 = 'drum head 1',
  d2 = 'drum head 2',
  d3 = 'drum head 3',
  d4 = 'drum head 4',
  d5 = 'drum head 5',
  d6 = 'drum head 6',
  d7 = 'drum head 7',
  d8 = 'drum head 8',
  d9 = 'drum head 9',
  C1 = 'cymbal 1',
  C2 = 'cymbal 2',
  C3 = 'cymbal 3',
}

nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC = {
  r = 'detune modulator',
  F = 'detune operator',
  H = 'resonance center',
  P = 'resonance center',
  d = 'resonance center',
  C = 'tune & filter',
}

nd2_fmt.TONE_WAVE_SPECTRA_DESC = {
  A1 = nil,
  A2 = 'detune 2nd osc',
  A3 = 'detune 2nd osc',
  A4 = 'detune 2nd osc',
  A5 = 'detune 2nd osc',
  A6 = 'initial pulse width',
  r1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['r'],
  r2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['r'],
  t1 = 'detune 2nd osc',
  F1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F4 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F5 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  F6 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['F'],
  H1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H4 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H5 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H6 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  H7 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['H'],
  P1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['P'],
  P2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['P'],
  P3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['P'],
  P4 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['P'],
  d1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d4 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d5 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d6 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d7 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d8 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  d9 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['d'],
  C1 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['C'],
  C2 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['C'],
  C3 = nd2_fmt.TONE_WAVE_FAM_SPECTRA_DESC['C'],
}

nd2_fmt.TONE_WAVE_DESC = {
  A1 = 'sine',
  A2 = 'triangle',
  A3 = 'saw',
  A4 = 'square',
  A5 = 'square hpf',
  A6 = 'pulse',
  r1 = 'RM 1',
  r2 = 'RM 2',
  t1 = 'T-bridge',
  F1 = 'FM 1',
  F2 = 'FM 2',
  F3 = 'FM 3',
  F4 = 'FM 4',
  F5 = 'FM 5',
  F6 = 'FM 6',
  H1 = 'harmonic res 1',
  H2 = 'harmonic res 2',
  H3 = 'harmonic res 3',
  H4 = 'harmonic res 4',
  H5 = 'harmonic res 5',
  H6 = 'harmonic res 6',
  H7 = 'harmonic res 7',
  P1 = 'tuned perc 1',
  P2 = 'tuned perc 2',
  P3 = 'tuned perc 3',
  P4 = 'tuned perc 4',
  d1 = 'drum head 1',
  d2 = 'drum head 2',
  d3 = 'drum head 3',
  d4 = 'drum head 4',
  d5 = 'drum head 5',
  d6 = 'drum head 6',
  d7 = 'drum head 7',
  d8 = 'drum head 8',
  d9 = 'drum head 9',
  C1 = 'cymbal 1',
  C2 = 'cymbal 2',
  C3 = 'cymbal 3',
}

nd2_fmt.TONE_WAVES = {
  'A1', 'A2', 'A3', 'A4', 'A5', 'A6',
  'r1', 'r2',
  't1',
  'F1', 'F2', 'F3', 'F4', 'F5', 'F6',
  'H1', 'H2', 'H3', 'H4', 'H5', 'H6', 'H7',
  'P1', 'P2', 'P3', 'P4',
  'd1', 'd2', 'd3', 'd4', 'd5', 'd6', 'd7', 'd8', 'd9',
  'C1', 'C2', 'C3',
}

nd2_fmt.TONE_WAVES_CC_VALS = {
  A1 = 75, A2 = 85, A3 = 79, A4 = 82, A5 = 118, A6 = 121,
  r1 = 124, r2 = 127,
  t1 = 114,
  F1 = 92, F2 = 95, F3 = 98, F4 = 101, F5 = 105, F6 = 108,
  H1 = 0, H2 = 4, H3 = 7, H4 = 10, H5 = 14, H6 = 17, H7 = 20,
  P1 = 49, P2 = 53, P3 = 56, P4 = 59,
  d1 = 23, d2 = 27, d3 = 30, d4 = 33, d5 = 36, d6 = 40, d7 = 43, d8 = 46, d9 = 88,
  C1 = 69, C2 = 72, C3 = 111,
}

nd2_fmt.NOISE_FILTER_TYPES = {
  "LP12", "LP24",
  "bP6", "bP12",
  "HP12", "HP24",
  "HPhc",
}

nd2_fmt.NOISE_FILTER_TYPES_CC_VALS = {
  LP12 = 0, LP24 = 22,
  bP6 = 43, bP12 = 64,
  HP12 = 85, HP24 = 106,
  HPhc = 127,
}

-- NB: in the order of the values of the param (which is the order of `CLICK_TYPES_CC_VALS`)
nd2_fmt.CLICK_TYPES = {
  "n1", "n2", "n3", "n4", "n5", "n6", "n7", "n8", "n9",
  "P1", "P2", "P3", "P4", "P5", "P6", "P7", "P8", "P9",
  "PH1", "PH2", "PH3", "PH4", "PH5", "PH6", "PH7", "PH8", "PH9",
  "C1", "C2", "C3", "C4", "C5", "C6", "C7", "C8", "C9",
}

nd2_fmt.CLICK_TYPES_CC_VALS = {
  n1 = 0, n2 = 4, n3 = 8, n4 = 11, n5 = 15, n6 = 19, n7 = 22, n8 = 26, n9 = 30,
  P1 = 33, P2 = 37, P3 = 40, P4 = 44, P5 = 48, P6 = 51, P7 = 55, P8 = 59, P9 = 62,
  PH1 = 66, PH2 = 69, PH3 = 73, PH4 = 77, PH5 = 80, PH6 = 84, PH7 = 88, PH8 = 91, PH9 = 95,
  C1 = 98, C2 = 102, C3 = 106, C4 = 109, C5 = 113, C6 = 117, C7 = 120, C8 = 124, C9 = 127,
}

nd2_fmt.NOISE_ATTACK_MODES = {
  'AD',
  'LFO1', 'LFO2', 'LFO3',
  'Clap1', 'Clap2', 'Clap3', 'Clap4', 'Clap5', 'Clap6', 'Clap7', 'Clap8', 'Clap9'
}

nd2_fmt.DIST_TYPES = {
  "drv", "srr", "ring",
}

nd2_fmt.DIST_TYPES_CC_VALS = {
  drv = 0, srr = 64, ring = 127,
}

-- NB: in the order of the values of the param, the ones >= 1000 Hz are in kHz
nd2_fmt.EQ_FREQS = {
  "50", "70", "80", "100", "120", "150", "170", "200", "230", "260",
  "300", "330", "380", "420", "470", "520", "580", "640", "710", "780",
  "860", "950", "1.0", "1.1", "1.3", "1.4", "1.5", "1.7", "1.8", "2.0",
  "2.2", "2.4", "2.6", "2.8", "3.1", "3.3", "3.7", "4.0", "4.3", "4.7",
  "5.1", "5.6", "6.1", "6.6", "7.2", "7.9", "8.6", "9.3", "10.0", "11.0",
  "12.0",
}


-- ------------------------------------------------------------------------

return nd2_fmt
