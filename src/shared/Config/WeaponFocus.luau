--!strict
-- The sharp band shifts from the magazine to just past the rear sight and ends beyond the inspected weapon.
return table.freeze({
	HipEdge = 1.85,
	AimEdge = 2.16,
	ReloadEdge = 1.12,
	InspectionRange = 5,
	HipNear = 0.12,
	AimNear = 0.3,
	-- Leave the edge of the magnified optic more distinct.
	AimNearByWeapon = table.freeze({ Vesper = 0.18 }) :: { [string]: number },
	InspectFar = 0.09,
	CheckInterval = 0.25,
})
