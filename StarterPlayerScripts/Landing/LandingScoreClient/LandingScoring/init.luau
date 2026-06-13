-- LandingScoring
-- Maps a podium tier's Score attribute to a display label + color.
-- Raycast detection is delegated to LandingDetector.

local LandingDetector = require(script:WaitForChild("LandingDetector"))

local LandingScoring = {}

-- Tier lookup: score -> display info. 10 tiers from outer rim to center.
LandingScoring.TIERS = {
	[10]  = { score = 10,  label = "Just made it!",     color = Color3.fromRGB(180, 60, 60)   },
	[20]  = { score = 20,  label = "Keep trying!",      color = Color3.fromRGB(200, 80, 50)   },
	[30]  = { score = 30,  label = "Getting closer!",   color = Color3.fromRGB(220, 110, 40)  },
	[40]  = { score = 40,  label = "Not bad!",          color = Color3.fromRGB(230, 140, 30)  },
	[50]  = { score = 50,  label = "Nice landing!",     color = Color3.fromRGB(240, 170, 30)  },
	[60]  = { score = 60,  label = "Great job!",        color = Color3.fromRGB(245, 200, 40)  },
	[70]  = { score = 70,  label = "Awesome!",          color = Color3.fromRGB(200, 220, 50)  },
	[80]  = { score = 80,  label = "Amazing!",          color = Color3.fromRGB(140, 230, 70)  },
	[90]  = { score = 90,  label = "Incredible!",       color = Color3.fromRGB(80, 240, 100)  },
	[100] = { score = 100, label = "PERFECT LANDING!",  color = Color3.fromRGB(255, 215, 0)   },
}

-- Fallback when the player misses the podium entirely.
LandingScoring.MISS = { score = 0, label = "Try again!", color = Color3.fromRGB(255, 80, 80) }

--- Given a score value (from a Part's Score attribute), return the tier info.
function LandingScoring.getTierFromScore(score: number)
	return LandingScoring.TIERS[score] or LandingScoring.MISS
end

--- Detect which podium tier the character landed on.
--- Uses LandingDetector for raycasting, then maps the Score attribute to a tier.
--- Returns (tierTable, hitPart).
function LandingScoring.detectLanding(character: Model)
	local hit = LandingDetector.detectBest(character)
	if not hit then
		return LandingScoring.MISS, nil
	end

	local hitPart = hit.part
	local score = hitPart:GetAttribute("Score")
	if not score then
		return LandingScoring.MISS, hitPart
	end

	return LandingScoring.getTierFromScore(score), hitPart
end

return LandingScoring
