local _,ns=...
ns.L.pointSync="Checking combo points"
ns.L.pointSyncWhy="The last action succeeded. Waiting for fresh combo points before repeating the recommendation."

-- This is a display guard only. Never invent a debit, hit or combo point.
-- A server success can arrive before the corresponding power event.
local pending
function ns.ResetAction() pending=nil end

function ns.ActionSucceeded(id,old,key,now)
    local k=old.known
    if not k or not old.valid or old.busy then return end
    local spend=id==k.evis or id==k.slice
    local build=id==k.strike or id==k.backstab or id==k.shank or id==k.ambush or id==k.cheap or id==k.garrote
    if not spend and not build then return end
    pending=nil
    if not old.cp or (spend and old.cp==0) or (build and k[key]~=id) then return end
    -- During established Slice upkeep, a funded two-builder route can
    -- still start with the same strike whether or not the first hit landed.
    local price=old.cost and old.cost[key]
    if build and (id==k.strike or id==k.backstab) and not old.short
        and old.sliceLeft and old.sliceLeft>2 and old.cp+1<ns.FinishAt(old)
        and price and price>0 and old.energy and old.energy>=2*price then return end
    pending={points=old.cp,energy=old.energy,book=k,spend=spend,untilTime=now+(spend and 0.65 or 0.35)}
end

function ns.ConfirmAction(s,key,reason,detail,now)
    if not pending then return key,reason,detail end
    if not s.valid or now>=pending.untilTime or pending.book~=s.known
        or (s.cp and s.cp~=pending.points)
        or (not pending.spend and pending.energy and s.energy and pending.energy~=s.energy) then
        pending=nil
        return key,reason,detail
    end
    if not key or s.confirmEnergy or (reason~="BUILD" and reason~="SPEND" and reason~="REFRESH"
        and reason~="ENERGY" and reason~="WAIT" and reason~="BURST" and reason~="HASTE") then
        return key,reason,detail
    end
    s.plan,s.actionDeadline=nil,pending.untilTime
    return key,"CONFIRM","POINT_SYNC"
end
