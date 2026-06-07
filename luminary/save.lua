-- luminary/save.lua
-- luminary engine // persistence: cartdata + schema version + fail-safe defaults
-- author: yosef ben abraham
-- status: skeleton -- filled in S3
--
-- note: the save schema version is INDEPENDENT of the game's semver.
-- bump save_schema only when the dget/dset layout changes.

save_schema=1

-- open a cartdata namespace; validate schema, reset on mismatch
function save_open(namespace)
 cartdata(namespace)
 -- TODO S3: read stored schema slot; if != save_schema, wipe to defaults
end

-- read with default + optional [lo,hi] clamp (corruption-safe)
function save_get(i,default,lo,hi)
 local v=dget(i)
 if v==nil then return default end
 -- TODO S3: if lo/hi given, clamp + reject out-of-range as corrupt
 return v
end

function save_set(i,v) dset(i,v) end
