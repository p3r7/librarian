
local nd2_sysex = {}


-- ------------------------------------------------------------------------
-- deps

local midiutil = include('librarian/lib/midiutil')


-- ------------------------------------------------------------------------
-- consts

local SYSEX_CLAVIA = 0x33

local MTCH_UUID      = 'uuid'
local MTCH_BANK      = 'bank'
local MTCH_PGM       = 'pgm'
local MTCH_CHECKSUM  = 'checksum'


-- ------------------------------------------------------------------------
-- ping

nd2_sysex.SYSEX_PING_RQ = {SYSEX_CLAVIA, 0x7f, 0x7f, 0x07, 0x00, 0x06, 0x00, 0x7f}
-- NB: not sure this response is universal!
-- tested against 2
nd2_sysex.SYSEX_PING_RESP = {SYSEX_CLAVIA, 0x7f, 0x19, 0x07, 0x00, 0x07, 0x00,
                       0x00, 0x4b, 0x00, 0x00, 0x37, 0x40, 0x18}

function nd2_sysex.ping(midi_dev)
  local payload = midiutil.sysex_with_header(nd2_sysex.SYSEX_PING_RQ)
  midiutil.print_byte_array_midiox(payload)
  midi.send(midi_dev, payload)
end

function nd2_sysex.is_pong(payload)
  return midiutil.are_equal_byte_arrays(midiutil.sysex_sans_header(payload),
                                        nd2_sysex.SYSEX_PING_RESP)
end


-- ------------------------------------------------------------------------
-- sysex - get uuid

nd2_sysex.DEFAULT_UUID = 0x08

nd2_sysex.SYSEX_UUID_RQ = {SYSEX_CLAVIA, 0x7f, 0x7f, 0x07, 0x00, 0x02, 0x3a}
nd2_sysex.SYSEX_UUID_RESP = {SYSEX_CLAVIA, 0x7f, 0x19, 0x07, 0x00, 0x03, 0x02,
                       0x07, 0x00, MTCH_UUID, 0x03, 0x48}

function nd2_sysex.ask_uuid(midi_dev)
  local payload = midiutil.sysex_with_header(nd2_sysex.SYSEX_UUID_RQ)
  midi.send(midi_dev, payload)
end

function nd2_sysex.extract_uuid(payload)
  local ok, matches = midiutil.sysex_match(midiutil.sysex_sans_header(payload),
                                           nd2_sysex.SYSEX_UUID_RESP)
  if ok then
    return true, matches[MTCH_UUID]
  end

  return false, nil
end

function nd2_sysex.is_uuid_resp(payload)
  local ok, _ = nd2_sysex.extract_uuid(payload)
  return ok
end


-- ------------------------------------------------------------------------
-- sysex - in-mem pgm dump

-- NB: using a key combo on the device, we can trig a PGM DUMP of the program as it exists in memory
-- i.e. with all the (unsaved) modifications
-- sadly there doesn't seem to be a request to trig this PGM DUMP
-- for the saved version, see fn `pgm_dump` below

nd2_sysex.SYSEX_MEM_PGM_DUMP_RESP_HEADER = {
  SYSEX_CLAVIA, 0x7f, 0x19, 0x08, 0x03, 0x06, 0x00, 0x00, 0x04, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
}

-- nd2_sysex.SYSEX_PGM_MEM_RQ = {SYSEX_CLAVIA, 0x7f, 0x7f, MTCH_UUID, 0x03, 0x07,
--                         0x00, 0x00, MTCH_CHECKSUM}

-- function nd2_sysex.mem_pgm_dump(midi_dev, uuid, bank, pgm)
--   local payload = midiutil.sysex_with_header(nd2_sysex.SYSEX_PGM_MEM_RQ)
--   local vars = {
--     [MTCH_UUID] = uuid,
--     [MTCH_BANK] = 0x40 + bank - 1,
--     [MTCH_PGM] = pgm - 1,
--     [MTCH_CHECKSUM] = pgm_rq_checksum(bank, pgm),
--   }
--   payload = midiutil.sysex_valorized(payload, vars)
--   midi.send(midi_dev, payload)
-- end

function nd2_sysex.is_mem_pgm_dump(payload)
  local payload = midiutil.sysex_sans_header(payload)
  -- return midiutil.are_equal_byte_arrays(payload,
  --                                       nd2_sysex.SYSEX_MEM_PGM_DUMP_RESP_HEADER)

  local ok, _matches = midiutil.sysex_match(tab_sliced(payload, 1, #nd2_sysex.SYSEX_MEM_PGM_DUMP_RESP_HEADER),
                                            nd2_sysex.SYSEX_MEM_PGM_DUMP_RESP_HEADER)
  if ok then
    return true
  end

  return false
end


nd2_sysex.pgm_layout = {
  nb_voices = 6,
  voice_stride_bytes = 32,
  voice_data_bytes = 30,
  bits_per_byte = 7,

  fields = {
    noise_filter_type =        { offset = 0, len = 3, n = 7 },
    noise_filter_freq =        { offset = 3, len = 6, n = 51 },
    noise_filter_q =           { offset = 9, len = 5, n = 21 },
    noise_amp_eg_a =           { offset = 20, len = 6, n = 51 },
    noise_amp_eg_a_mode =      { offset = 28, len = 4, n = 13 },
    noise_amp_eg_d_type =      { offset = 32, len = 2, n = 3 },
    noise_amp_eg_d =           { offset = 34, len = 6, n = 51 },
    noise_amp_eg_d_lo =        { offset = 40, len = 6, n = 52 },
    fx_dist =                  { offset = 46, len = 6, n = 51 },
    fx_dist_type =             { offset = 55, len = 2, n = 3 },
    fx_eq_gain =               { offset = 57, len = 6, n = 49 },
    fx_eq_freq =               { offset = 63, len = 6, n = 51 },
    fx_echo_bpm =              { offset = 69, len = 10, n = 1024 },
    fx_echo_fdbk =             { offset = 79, len = 5, n = 30 },
    fx_echo =                  { offset = 84, len = 5, n = 21 },
    level =                    { offset = 89, len = 6, n = 51 },
    tone_wave =                { offset = 100, len = 6, n = 40 },
    tone_spectra =             { offset = 106, len = 7, n = 100 },
    tone_timbre_eg =           { offset = 113, len = 6, n = 51 },
    tone_timbre =              { offset = 119, len = 6, n = 51 },
    tone_timbre_eg_d =         { offset = 125, len = 6, n = 51 },
    tone_punch =               { offset = 134, len = 3, n = 6 },
    tone_amp_eg_d_type =       { offset = 138, len = 1, n = 2 },
    tone_amp_eg_d =            { offset = 139, len = 6, n = 51 },
    tone_amp_eg_d_low =        { offset = 145, len = 6, n = 52 },
    tone_pitch =               { offset = 151, len = 8, n = 256 },
    tone_bend =                { offset = 159, len = 7, n = 101 },
    tone_bend_time =           { offset = 166, len = 6, n = 51 },
    click_level =              { offset = 172, len = 6, n = 51 },
    click_type =               { offset = 178, len = 6, n = 36 },
    mixer_balance =            { offset = 184, len = 6, n = 41 },
    noise_filter_eg =          { offset = 191, len = 7, n = 101 },
    pan =                      { offset = 198, len = 6, n = 41 },
  },
}


-- ------------------------------------------------------------------------
-- sysex - pgm dump

nd2_sysex.SYSEX_PGM_DUMP_RESP_HEADER = {
  SYSEX_CLAVIA, 0x7f, 0x19, 0x08, 0x03, 0x08, MTCH_BANK, MTCH_PGM, 0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
}

-- NB: this is the checksum of the request, which only depends on the bank and pgm (it has nothing to do w/ what's in
-- the program, and we don't check the one of the dumps). it's an xor of one mask per bit of `bank - 1` and `pgm - 1`
-- (found from the requests of the 8 banks, which all match)
local PGM_RQ_CHECKSUM_BASE = 0x0e
local PGM_RQ_CHECKSUM_BANK_BITS = {0x19, 0x33, 0x66}
local PGM_RQ_CHECKSUM_PGM_BITS = {0x08, 0x10, 0x20, 0x40, 0x09, 0x12}

local function pgm_rq_checksum(bank, pgm)
  local checksum = PGM_RQ_CHECKSUM_BASE
  for i, mask in ipairs(PGM_RQ_CHECKSUM_BANK_BITS) do
    if ((bank - 1) >> (i - 1)) & 1 == 1 then
      checksum = checksum ~ mask
    end
  end
  for i, mask in ipairs(PGM_RQ_CHECKSUM_PGM_BITS) do
    if ((pgm - 1) >> (i - 1)) & 1 == 1 then
      checksum = checksum ~ mask
    end
  end
  return checksum
end

nd2_sysex.SYSEX_PGM_RQ = {SYSEX_CLAVIA, 0x7f, 0x7f, MTCH_UUID, 0x03, 0x07,
                          MTCH_BANK, MTCH_PGM, MTCH_CHECKSUM}

-- asks for the dump of the saved version of a program (`bank` and `pgm` are 1-based)
-- the response is either a pgm dump (see `is_pgm_dump`), or `is_empty_pgm_dump` if there's no program there
function nd2_sysex.pgm_dump(midi_device, uuid, bank, pgm)
  local payload = midiutil.sysex_with_header(nd2_sysex.SYSEX_PGM_RQ)
  local vars = {
    [MTCH_UUID] = uuid or nd2_sysex.DEFAULT_UUID,
    [MTCH_BANK] = 0x40 + bank - 1,
    [MTCH_PGM] = pgm - 1,
    [MTCH_CHECKSUM] = pgm_rq_checksum(bank, pgm),
  }
  payload = midiutil.sysex_valorized(payload, vars)
  midiutil.send_sysex(midi_device, payload)
end


function nd2_sysex.is_pgm_dump(payload)
  local payload = midiutil.sysex_sans_header(payload)
  -- return midiutil.are_equal_byte_arrays(payload,
  --                                       nd2_sysex.SYSEX_PGM_DUMP_RESP_HEADER)

  local ok, _matches = midiutil.sysex_match(tab_sliced(payload, 1, #nd2_sysex.SYSEX_PGM_DUMP_RESP_HEADER),
                                            nd2_sysex.SYSEX_PGM_DUMP_RESP_HEADER)
  if ok then
    return true
  end

  return false
end

-- NB: no pgm in that bank / slot
nd2_sysex.SYSEX_EMPTY_PGM_DUMP_RESP = {
  SYSEX_CLAVIA, 0x7f, 0x19, 0x08, 0x03, 0x09, MTCH_BANK, MTCH_PGM, 0x01, MTCH_CHECKSUM,
}

-- NB: returns the (1-based) bank and pgm of the dump
local function dump_id(payload, matcher)
  payload = midiutil.sysex_sans_header(payload)
  local ok, matches = midiutil.sysex_match(tab_sliced(payload, 1, #matcher), matcher)
  if ok and #payload >= #matcher then
    return matches[MTCH_BANK] + 1, matches[MTCH_PGM] + 1
  end
end

function nd2_sysex.pgm_dump_id(payload)
  return dump_id(payload, nd2_sysex.SYSEX_PGM_DUMP_RESP_HEADER)
end

function nd2_sysex.is_empty_pgm_dump(payload)
  return dump_id(payload, nd2_sysex.SYSEX_EMPTY_PGM_DUMP_RESP) ~= nil
end

function nd2_sysex.empty_pgm_dump_id(payload)
  return dump_id(payload, nd2_sysex.SYSEX_EMPTY_PGM_DUMP_RESP)
end

function nd2_sysex.get_pgm_dump_data(payload)
  local payload = midiutil.sysex_sans_header(payload)
  -- -4 is for the payload at the end
  return tab_sliced(payload, #nd2_sysex.SYSEX_PGM_DUMP_RESP_HEADER+1, -4)
end

-- mapping for params that have a different stored value between saved PGM
-- and in-memory PGM
nd2_sysex.saved_to_mem = {
  first_wave_with_decay_timbre = 23,

  -- noise_amp_eg_d, tone_amp_eg_d
  -- interpolated: 45
  decay = {
    5, 7, 9, 11, 12, 13, 15, 16, 17, 18,
    19, 20, 21, 22, 23, 24, 25, 26, 27, 28,
    28, 29, 30, 30, 31, 32, 32, 33, 34, 35,
    36, 36, 37, 38, 39, 39, 40, 41, 42, 43,
    43, 44, 44, 44, 45, 46, 47, 47, 48, 49,
    50,
  },

  -- noise_amp_eg_d_lo, tone_amp_eg_d_low
  -- interpolated: 15, 16, 18, 19, 20, 24, 25, 26, 30, 31, 32, 33, 34, 35, 36, 37, 38, 39, 40, 41, 42, 43, 44, 45, 46, 47, 48, 50
  lo = {
    0, 6, 8, 10, 12, 13, 14, 16, 17, 18,
    19, 20, 21, 22, 23, 24, 25, 26, 27, 28,
    28, 29, 30, 31, 31, 32, 32, 33, 34, 35,
    36, 36, 37, 38, 39, 39, 40, 41, 42, 43,
    43, 44, 44, 44, 45, 46, 47, 47, 48, 49,
    50,
  },

  -- tone_bend_time
  -- interpolated: 28, 30, 34, 35, 36, 37, 41, 42, 43, 47, 48
  bend = {
    0, 2, 4, 6, 9, 11, 14, 17, 22, 25,
    28, 29, 31, 33, 34, 36, 37, 38, 39, 40,
    41, 42, 43, 43, 44, 44, 45, 45, 46, 46,
    47, 47, 47, 47, 47, 47, 48, 48, 48, 49,
    49, 49, 49, 49, 49, 49, 49, 49, 50, 50,
    50,
  },

}

-- returns the raw value of each param of each voice (`voices[v][param]`), see `pgm_layout`
-- NB: idk wtf is bit #190 of each voice (byte 27, bit 5). it is set in ~3% of the factory programs
function nd2_sysex.parse_pgm_dump(payload)
  local data = nd2_sysex.get_pgm_dump_data(payload)

  local stride = nd2_sysex.pgm_layout.voice_stride_bytes
  local bits = nd2_sysex.pgm_layout.bits_per_byte
  if #data < stride * (nd2_sysex.pgm_layout.nb_voices - 1) + nd2_sysex.pgm_layout.voice_data_bytes then
    return nil, "pgm dump too short (" .. #data .. " bytes of data)"
  end

  local voices = {}
  for v=1,nd2_sysex.pgm_layout.nb_voices do
    local first_byte = (v - 1) * stride
    local stored = {}
    for p, f in pairs(nd2_sysex.pgm_layout.fields) do
      local val = 0
      for pos=f.offset,f.offset+f.len-1 do
        local byte = data[first_byte + (pos // bits) + 1]
        val = (val << 1) | ((byte >> (bits - 1 - pos % bits)) & 1)
      end
      stored[p] = val
    end
    voices[v] = stored
  end
  return voices
end


-- ------------------------------------------------------------------------

return nd2_sysex
