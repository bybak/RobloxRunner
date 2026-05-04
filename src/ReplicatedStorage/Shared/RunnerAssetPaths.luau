-- Пути к контенту в ReplicatedStorage (модели вставляются в Studio в эти папки, без InsertService).
-- ReplicatedStorage.RunnerAssets.Zombies     — Model (любые имена или имена = asset id)
-- ReplicatedStorage.RunnerAssets.Viewmodels — Model "Pistol", "Gun", "Flashlight" (опционально)

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunnerAssetPaths = {}

RunnerAssetPaths.ROOT_NAME = "RunnerAssets"
RunnerAssetPaths.ZOMBIES_FOLDER = "Zombies"
RunnerAssetPaths.VIEWMODELS_FOLDER = "Viewmodels"

function RunnerAssetPaths.getRoot(): Folder?
	return ReplicatedStorage:FindFirstChild(RunnerAssetPaths.ROOT_NAME) :: Folder?
end

function RunnerAssetPaths.getZombiesFolder(): Folder?
	local root = RunnerAssetPaths.getRoot()
	if not root then
		return nil
	end
	return root:FindFirstChild(RunnerAssetPaths.ZOMBIES_FOLDER) :: Folder?
end

function RunnerAssetPaths.getViewmodelsFolder(): Folder?
	local root = RunnerAssetPaths.getRoot()
	if not root then
		return nil
	end
	return root:FindFirstChild(RunnerAssetPaths.VIEWMODELS_FOLDER) :: Folder?
end

return RunnerAssetPaths
