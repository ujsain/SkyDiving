local WindConfig = {
	MinPushStrength = 14,
	MaxPushStrength = 25,

	SlowWindStrength = 2,

	DistanceThreshold = 500,

	FastWindParticles = 750,
	SlowWindParticles = 200,
}

function WindConfig._reload(data)
	if not data then return end
	for k, v in pairs(data) do
		if WindConfig[k] ~= nil and k ~= "_reload" then
			WindConfig[k] = v
		end
	end
end

return WindConfig
