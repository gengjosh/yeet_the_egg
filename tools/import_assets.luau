--!strict
-- Turns the three inserted Blender models into ReplicatedStorage.Assets.
-- Run in Edit mode, with this file and AssetData as ModuleScripts:
--   local run = require(path.import_assets)
--   return run(require(path.AssetData), { Pets = workspace.pets, Eggs = workspace.eggs, Props = workspace.props })
-- Pass true as a third argument to only report. The inserted models are not changed.
--
-- The importer can move, turn, rescale, rename and grey out the parts. Every
-- part's true centre is known, so this finds the one move + turn + scale that
-- maps those centres onto the imported ones and undoes it.
local ChangeHistoryService = game:GetService("ChangeHistoryService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

type Pair = { Part: MeshPart, Info: any, Asset: string, Name: string, Want: Vector3 }

local function vec(v: { number }): Vector3
	return Vector3.new(v[1], v[2], v[3])
end

local function clean(name: string): string
	return (string.gsub(string.lower(name), "[^%w]", ""))
end

local function sorted(v: Vector3): Vector3
	local list = { v.X, v.Y, v.Z }
	table.sort(list)
	return Vector3.new(list[1], list[2], list[3])
end

-- Matches by the part's own name or a parent's, ignoring suffixes like "_mesh" or ".001".
local function match(source: Instance, assets: any, notes: { string }): { Pair }
	local wanted = {}
	for asset, parts in assets do
		for name, info in parts do
			table.insert(wanted, { Key = clean(if name == "Main" then asset else asset .. name), Asset = asset, Name = name, Info = info })
		end
	end
	table.sort(wanted, function(a, b)
		return #a.Key > #b.Key
	end)
	local pairsFound: { Pair }, used = {}, {}
	for _, item in source:GetDescendants() do
		if not item:IsA("MeshPart") then
			continue
		end
		local hit: any = nil
		local at: Instance? = item
		while at and at ~= source and not hit do
			local name = clean(at.Name)
			for _, entry in wanted do
				local rest = if string.sub(name, 1, #entry.Key) == entry.Key then string.sub(name, #entry.Key + 1) else nil
				if rest and (string.match(rest, "^%d*$") or string.match(rest, "^mesh%d*$") or string.match(rest, "^node%d*$")) then
					hit = entry
					break
				end
			end
			at = at.Parent
		end
		if not hit then
			table.insert(notes, "unknown part " .. item:GetFullName())
		elseif used[hit] then
			table.insert(notes, `two parts match {hit.Asset}_{hit.Name}`)
		else
			used[hit] = true
			table.insert(pairsFound, { Part = item, Info = hit.Info, Asset = hit.Asset, Name = hit.Name, Want = vec(hit.Info.World) })
		end
	end
	for _, entry in wanted do
		if not used[entry] then
			table.insert(notes, `{entry.Asset}_{entry.Name} did not arrive`)
		end
	end
	return pairsFound
end

-- Best rotation (Horn's quaternion method), scale and move from Want to Part.Position.
local function solve(list: { Pair }): (CFrame, number, Vector3, Vector3)
	local a, b = Vector3.zero, Vector3.zero
	for _, pair in list do
		a += pair.Want
		b += pair.Part.Position
	end
	a /= #list
	b /= #list
	local s = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }
	local sizeA, sizeB = 0, 0
	for _, pair in list do
		local p, q = pair.Want - a, pair.Part.Position - b
		sizeA += p:Dot(p)
		sizeB += q:Dot(q)
		local pl, ql = { p.X, p.Y, p.Z }, { q.X, q.Y, q.Z }
		for i = 1, 3 do
			for j = 1, 3 do
				s[i][j] += pl[i] * ql[j]
			end
		end
	end
	assert(sizeA > 1e-6 and sizeB > 1e-6, "the parts are all in one spot")
	local norm = math.sqrt(sizeA * sizeB)
	for i = 1, 3 do
		for j = 1, 3 do
			s[i][j] /= norm
		end
	end
	local n = {
		{ s[1][1] + s[2][2] + s[3][3], s[2][3] - s[3][2], s[3][1] - s[1][3], s[1][2] - s[2][1] },
		{ s[2][3] - s[3][2], s[1][1] - s[2][2] - s[3][3], s[1][2] + s[2][1], s[3][1] + s[1][3] },
		{ s[3][1] - s[1][3], s[1][2] + s[2][1], -s[1][1] + s[2][2] - s[3][3], s[2][3] + s[3][2] },
		{ s[1][2] - s[2][1], s[3][1] + s[1][3], s[2][3] + s[3][2], -s[1][1] - s[2][2] + s[3][3] },
	}
	-- Largest eigenvector: square the shifted matrix until one direction is left.
	for i = 1, 4 do
		n[i][i] += 2
	end
	for _ = 1, 24 do
		local out, peak = {}, 0
		for i = 1, 4 do
			out[i] = {}
			for j = 1, 4 do
				local sum = 0
				for k = 1, 4 do
					sum += n[i][k] * n[k][j]
				end
				out[i][j] = sum
				peak = math.max(peak, math.abs(sum))
			end
		end
		for i = 1, 4 do
			for j = 1, 4 do
				out[i][j] /= peak
			end
		end
		n = out
	end
	local best, length = 1, 0
	for j = 1, 4 do
		local sum = n[1][j] ^ 2 + n[2][j] ^ 2 + n[3][j] ^ 2 + n[4][j] ^ 2
		if sum > length then
			best, length = j, sum
		end
	end
	length = math.sqrt(length)
	local w, x, y, z = n[1][best] / length, n[2][best] / length, n[3][best] / length, n[4][best] / length
	return CFrame.new(0, 0, 0, x, y, z, w), math.sqrt(sizeB / sizeA), a, b
end

local function buildKind(kind: string, source: Instance, assets: any, folder: Folder, notes: { string }): string
	local list = match(source, assets, notes)
	assert(#list >= 3, `{kind}: only {#list} parts matched; is this the right model?`)

	-- Fit, drop anything far off, and fit again.
	local good = list
	local turn, scale, a, b
	local function miss(pair: Pair): number
		return ((turn:Inverse() * ((pair.Part.Position - b) / scale)) + a - pair.Want).Magnitude
	end
	for _ = 1, 4 do
		turn, scale, a, b = solve(good)
		local ordered = {}
		for _, pair in list do
			table.insert(ordered, miss(pair))
		end
		table.sort(ordered)
		local limit = math.max(ordered[math.ceil(#ordered / 2)] * 3, 0.15)
		local keep = {}
		for _, pair in list do
			if miss(pair) <= limit then
				table.insert(keep, pair)
			end
		end
		if #keep < 3 or #keep == #good then
			break
		end
		good = keep
	end

	local worst, turned = 0, 0
	local broken: { [string]: boolean } = {}
	local made: { [string]: Model } = {}
	for _, pair in list do
		local off = miss(pair)
		worst = math.max(worst, off)
		local size = pair.Part.Size / scale
		local want = vec(pair.Info.Size)
		local thick = math.max(want.X, want.Y, want.Z)
		if off > 0.3 or (sorted(size) - sorted(want)).Magnitude > 0.1 + thick * 0.08 then
			table.insert(notes, `{pair.Asset}_{pair.Name} does not fit ({string.format("%.2f", off)} studs off); {pair.Asset} skipped`)
			broken[pair.Asset] = true
			continue
		end
		local model = made[pair.Asset]
		if not model then
			model = Instance.new("Model")
			model.Name = pair.Asset
			made[pair.Asset] = model
		end
		local part = pair.Part:Clone()
		part:ClearAllChildren() -- welds, or a texture on a flat-colour part
		part.Name = pair.Name
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = true, false, false, false, true
		part.TextureID = ""
		part.Transparency = 0
		part.Color = Color3.fromHex(pair.Info.Color)
		part.Material = if pair.Info.Glow then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.MaterialVariant = if pair.Info.Stud then "Stud" else ""
		part.Size = size
		pcall(function()
			(part :: any).CollisionFidelity = Enum.CollisionFidelity.Box
		end)
		local offset = vec(pair.Info.Offset)
		local rotation = (turn:Inverse() * pair.Part.CFrame.Rotation):Orthonormalize()
		local _, angle = rotation:ToAxisAngle()
		if math.abs(angle) < 0.02 then
			rotation = CFrame.identity
		else
			turned += 1
		end
		part.CFrame = CFrame.new(offset) * rotation
		part.PivotOffset = CFrame.identity
		part:SetAttribute("Offset", offset)
		part:SetAttribute("Pivot", vec(pair.Info.Pivot))
		part:SetAttribute("Glow", pair.Info.Glow == true)
		part:SetAttribute("OnHead", pair.Info.OnHead == true)
		for _, key in { "Stud", "Eye", "Moves", "Joint" } do
			part:SetAttribute(key, pair.Info[key] or nil)
		end
		-- Only non-identity if the importer stored the mesh turned.
		part:SetAttribute("Rotation", rotation)
		part.Parent = model
	end

	local count = 0
	local core = if kind == "Pets" then "Body" elseif kind == "Eggs" then "Shell" else nil
	for asset in assets do
		local model = made[asset]
		if model and not broken[asset] then
			local primary = if core then model:FindFirstChild(core) :: BasePart? else nil
			if core and not primary and asset ~= "EggShards" then
				table.insert(notes, `{asset} has no {core}; skipped`)
				continue
			end
			if primary then
				primary.PivotOffset = primary.CFrame:Inverse() -- pivot at the asset's origin
				model.PrimaryPart = primary
			else
				model.WorldPivot = CFrame.identity
			end
			model.Parent = folder
			count += 1
		end
	end
	return string.format("%s: %d assets from %d parts, import scale %.4f, worst fit %.3f studs, %d parts stored turned", kind, count, #list, scale, worst, turned)
end

return function(data: any, sources: { [string]: Instance }, reportOnly: boolean?): string
	local old = ReplicatedStorage:FindFirstChild("Assets")
	assert(not old or old:GetAttribute("BlenderImport"), "ReplicatedStorage.Assets exists and was not made by this script; rename it first")
	local root = Instance.new("Folder")
	root.Name = "Assets"
	root:SetAttribute("BlenderImport", true)
	local report = {}
	for _, kind in { "Pets", "Eggs", "Props", "Pads", "Scenery" } do
		if data[kind] and sources[kind] then
			local folder = Instance.new("Folder")
			folder.Name = kind
			folder.Parent = root
			local notes = {}
			local ok, line = pcall(buildKind, kind, sources[kind], data[kind], folder, notes)
			table.insert(report, if ok then line else `{kind} FAILED: {line}`)
			for _, note in notes do
				table.insert(report, "  - " .. note)
			end
			for asset, boxes in data.Colliders or {} do
				local model = folder:FindFirstChild(asset)
				for _, box in if model then boxes else {} do
					local part = Instance.new("Part")
					part.Name = "Collider"
					part.Size, part.CFrame = vec(box.Size), CFrame.new(vec(box.At))
					part.Transparency, part.Anchored, part.CastShadow = 1, true, false
					part.Parent = model
				end
			end
			if not ok then
				root:Destroy()
				table.insert(report, "Nothing was changed.")
				return table.concat(report, "\n")
			end
		else
			table.insert(report, kind .. ": not given")
		end
	end
	if reportOnly then
		root:Destroy()
		table.insert(report, "Report only; nothing was changed.")
	else
		if old then
			-- New models replace the ones with the same name; the rest stay.
			for _, folder in root:GetChildren() do
				local into = old:FindFirstChild(folder.Name)
				if not into then
					folder.Parent = old
					continue
				end
				for _, model in folder:GetChildren() do
					local before = into:FindFirstChild(model.Name)
					if before then
						before:Destroy()
					end
					model.Parent = into
				end
			end
			root:Destroy()
		else
			root.Parent = ReplicatedStorage
		end
		ChangeHistoryService:SetWaypoint("Import models")
	end
	return table.concat(report, "\n")
end
