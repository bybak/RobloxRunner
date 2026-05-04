export type WeaponDef = {
	Id: string,
	Name: string,
	Damage: number,
	FireInterval: number,
	Magazine: number,
	Reserve: number,
	ReloadTime: number,
	PickupAmmo: number,
}

local weapons: { WeaponDef } = {
	{
		Id = "pistol",
		Name = "Пистолет",
		Damage = 1,
		FireInterval = 0.28,
		Magazine = 15,
		Reserve = 45,
		ReloadTime = 1.7,
		PickupAmmo = 30,
	},
	{
		Id = "rifle",
		Name = "Винтовка",
		Damage = 2,
		FireInterval = 0.1,
		Magazine = 30,
		Reserve = 90,
		ReloadTime = 2.1,
		PickupAmmo = 45,
	},
	{
		Id = "magnum",
		Name = "Магнум",
		Damage = 3,
		FireInterval = 0.55,
		Magazine = 6,
		Reserve = 18,
		ReloadTime = 2.4,
		PickupAmmo = 12,
	},
}

local byId: { [string]: WeaponDef } = {}
for _, w in weapons do
	byId[w.Id] = w
end

return {
	List = weapons,
	ById = byId,
	DefaultWeaponIndex = 1,
	ZombieMaxHp = 3,
}
