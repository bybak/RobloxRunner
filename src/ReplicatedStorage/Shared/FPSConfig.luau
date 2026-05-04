-- Глобальные настройки мобильного FPS / раннера
return {
	-- Звук выстрела (клиент). Рабочий публичный SFX; при тишине замените в Studio.
	FireSoundId = "rbxassetid://131961136",
	-- Доп. поворот «Pistol» после базы в RunnerClient (180° Y + малый наклон). Подстройте при смене модели.
	ViewmodelPistolRotationDegrees = Vector3.new(0, 0, 0),
	-- Движение раннера (мир)
	RunSpeed = 38,
	StrafeSpeed = 34,
	StrafeSmoothing = 12,

	-- Камера / look (правая половина экрана)
	DefaultLookSensitivityX = 0.0032,
	DefaultLookSensitivityY = 0.0026,
	MinPitch = -1.15,
	MaxPitch = 1.1,

	-- Ландшафт: ширина viewport >= высоты (не используем порог 1.25 — иначе «ложный портрет» в Studio/окнах 5:4 и т.п.)

	-- Зомби
	ZombieWalkSpeed = 7,
	ZombieAttackRange = 3.2,
	ZombieSpawnHalfWidthX = 120,
	ZombieHp = 3,

	-- Граната
	GrenadeCooldown = 4.5,
	GrenadeRadius = 22,
	GrenadeDamage = 5,

	-- Частицы (мобильная экономия)
	MaxHitParticlesBurst = 14,
	MuzzleFlashTime = 0.06,

	-- Вьюмодель / отдача
	CameraShakeShoot = 0.12,
	WeaponBobAmp = 0.06,
	WeaponSwayAmp = 0.02,
	VignetteAlpha = 0.35,

	-- Дистанция раннера / rebase (из GameConfig можно дублировать)
	FirstZombieDistanceMeters = 45,
	SpawnDistanceAhead = 110,
	DespawnDistanceBehind = 55,
	RebasePlayerZBelow = -115,
	RebaseShiftZ = 115,
}
