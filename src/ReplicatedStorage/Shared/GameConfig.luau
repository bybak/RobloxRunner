-- Настройки раннера (только мобильные управление)
return {
	RunSpeed = 42,
	StrafeSpeed = 32,
	MaxStrafe = 1,

	SpawnDistanceAhead = 120,
	DespawnDistanceBehind = 50,

	-- Хаотичный спавн: ширина по X (поле «карты»), шаг вперёд по Z между «волнами»
	ZombieSpawnHalfWidthX = 140,
	MinZombieGapZ = 7,
	MaxZombieGapZ = 22,
	ZombiesPerBatchMin = 1,
	ZombiesPerBatchMax = 4,
	-- Не больше столько зомби за кадр (пул + лимит снимают лаги)
	MaxZombieSpawnsPerFrame = 10,

	ZombieSize = Vector3.new(2.2, 5.2, 1.2),

	-- Единая стартовая точка раннера (сервер телепортирует сюда; клиент бежит с этой Z)
	StartPosition = Vector3.new(0, 4, 40),

	-- С какой дистанции включать волны (0 = первая волна сразу при старте забега)
	FirstZombieDistanceMeters = 0,
	-- Интервал между волнами по той же дистанции
	ZombieWaveSpacingMeters = 10,

	-- Усложнение: старт с малым числом зомби впереди, каждые ZombieDifficultyStepMeters +ZombieTargetAheadPerTier, до потолка.
	ZombieDifficultyStepMeters = 300,
	-- Сколько зомби «держать впереди» в начале забега (далее растёт по тиру).
	ZombieStartTargetAhead = 2,
	ZombieTargetAheadPerTier = 10,
	ZombieTargetAheadMax = 40,
	-- Безопасная дистанция спавна перед игроком: даём время увернуться.
	ZombieSpawnNearSafe = 58,
	ZombieSpawnFarSafe = 132,

	MobileGyroSensitivity = 2.4,
	MobileGyroDeadzone = 0.12,

	RebasePlayerZBelow = -115,
	RebaseShiftZ = 115,

	-- Пул частей на игрока (создаётся при старте забега)
	ZombiePoolSize = 48,

	AnimRunR15 = "rbxassetid://507767968",
	AnimRunR6 = "rbxassetid://507751503",
}
