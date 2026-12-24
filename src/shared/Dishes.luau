--!strict
-- What visitors order, and how bowls are filled to match.
--
-- A bowl is a list of ingredients written as text, such as "Broth,Noodles",
-- always in the same order. The order they were scooped in doesn't matter.

local Types = require(script.Parent.Types)

export type Dish = {
	id: Types.DishId,
	title: string,
	ingredients: { Types.IngredientId },
}

local Dishes = {}

-- What to call each ingredient on screen, in the order bowls list them.
Dishes.ingredients = {
	{ id = "Broth", title = "Broth" },
	{ id = "Noodles", title = "Noodles" },
	{ id = "Meat", title = "Meat" },
	{ id = "Greens", title = "Greens" },
} :: { { id: Types.IngredientId, title: string } }

Dishes.list = {
	{ id = "NoodleSoup", title = "Noodle Soup", ingredients = { "Broth", "Noodles" } },
	{ id = "BeefStew", title = "Beef Stew", ingredients = { "Broth", "Meat" } },
	{ id = "GardenSoup", title = "Garden Soup", ingredients = { "Broth", "Greens" } },
	{ id = "BeefNoodles", title = "Beef Noodles", ingredients = { "Noodles", "Meat", "Greens" } },
	{ id = "FullBowl", title = "The Full Bowl", ingredients = { "Broth", "Noodles", "Meat", "Greens" } },
} :: { Dish }

local byId: { [string]: Dish } = {}
for _, dish in Dishes.list do
	byId[dish.id] = dish
end

local function write(isIn: (ingredient: Types.IngredientId) -> boolean): string
	local names: { string } = {}
	for _, ingredient in Dishes.ingredients do
		if isIn(ingredient.id) then
			table.insert(names, ingredient.id)
		end
	end
	return table.concat(names, ",")
end

function Dishes.get(id: Types.DishId): Dish
	return byId[id]
end

-- True if this ingredient is already in the bowl.
function Dishes.contains(bowl: string, ingredient: Types.IngredientId): boolean
	return table.find(string.split(bowl, ","), ingredient :: string) ~= nil
end

-- The bowl with one more ingredient in it. Nothing goes in twice.
function Dishes.add(bowl: string, ingredient: Types.IngredientId): string
	return write(function(id)
		return id == ingredient or Dishes.contains(bowl, id)
	end)
end

-- True if the bowl holds everything in the recipe and nothing else.
function Dishes.matches(bowl: string, id: Types.DishId): boolean
	local recipe = byId[id].ingredients
	return bowl == write(function(ingredient)
		return table.find(recipe, ingredient) ~= nil
	end)
end

return Dishes
