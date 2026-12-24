-- AstWarn: a warning system with its own window (!warns).
-- Works with any admin mod that supports CAMI (Aster, and others). Permissions:
--   "Aster Warning Warn"     give warnings            (default: admin and up)
--   "Aster Warning Remove"   remove warnings          (default: admin and up)
--   "Aster Warning Settings" change the AstWarn rules (default: superadmin and up)
--   "Aster Warning Reasons"  edit saved reasons      (default: superadmin and up; not used with Aster)
-- In Aster these show in the Groups tab, so each rank can be given them.
AstWarn=AstWarn or {}
AstWarn.Version="1.0.0"
if SERVER then
    AddCSLuaFile("astwarn/cami.lua")
    AddCSLuaFile("astwarn/cl_astwarn.lua")
end
include("astwarn/cami.lua")
for _,p in ipairs({
    {Name="Aster Warning Warn",MinAccess="admin",Description="Give warnings in the Aster Warning window (!warns) or with !warn."},
    {Name="Aster Warning Remove",MinAccess="admin",Description="Remove warnings in the Aster Warning window."},
    {Name="Aster Warning Reasons",MinAccess="superadmin",Description="Add and remove saved warning reasons. Only without Aster: with Aster, reasons are edited in the Aster menu (Settings, Reasons)."},
    {Name="Aster Warning Settings",MinAccess="superadmin",Description="Change Aster Warning rules: when warnings expire and automatic kicks and bans."},
}) do CAMI.RegisterPrivilege(p) end
if SERVER then include("astwarn/sv_astwarn.lua") else include("astwarn/cl_astwarn.lua") end
