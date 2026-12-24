--!strict
-- The single list of remotes. The server creates them and clients wait for them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type RemoteName =
	"RequestBite"
	| "RequestParry"
	| "BiteResult"
	| "HazardTell"
	| "HazardResult"
	| "ShiftState"
	| "Rejected"

local REMOTE_NAMES: { RemoteName } = {
	"RequestBite",
	"RequestParry",
	"BiteResult",
	"HazardTell",
	"HazardResult",
	"ShiftState",
	"Rejected",
}
local FOLDER_NAME = "Remotes"

local Net = {}

-- Server only. Call once, before any service starts.
function Net.CreateAll()
	local folder = Instance.new("Folder")
	folder.Name = FOLDER_NAME
	for _, name in REMOTE_NAMES do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
	end
	-- Parented last so clients never see a half-filled folder.
	folder.Parent = ReplicatedStorage
end

function Net.Get(name: RemoteName): RemoteEvent
	return ReplicatedStorage:WaitForChild(FOLDER_NAME):WaitForChild(name) :: RemoteEvent
end

return Net
