--[[
	Maskottchen-Quiz (Niveau Grundschule, ca. 4. Klasse)
	- Rechnen: Plus/Minus bis 100, kleines Einmaleins
	- Lückensätze: das passende Wort + 3 Wörter, die gar nicht passen
	Quiz.Generate(lang) -> { kind, question, choices = {4 Texte}, correct = Index }
]]

local Quiz = {}

-- Lückensätze: answer passt, wrong passen überhaupt nicht
Quiz.Sentences = {
	{ de = "Ich gehe mit meinem ___ Gassi.", en = "I take my ___ for a walk.",
		answer = { de = "Hund", en = "dog" }, wrong = { de = { "Tisch", "Wolke", "Löffel" }, en = { "table", "cloud", "spoon" } } },
	{ de = "Im Winter fällt weißer ___.", en = "In winter, white ___ falls.",
		answer = { de = "Schnee", en = "snow" }, wrong = { de = { "Käse", "Schuh", "Bleistift" }, en = { "cheese", "shoe", "pencil" } } },
	{ de = "Die Kuh gibt uns ___.", en = "The cow gives us ___.",
		answer = { de = "Milch", en = "milk" }, wrong = { de = { "Steine", "Autos", "Briefe" }, en = { "stones", "cars", "letters" } } },
	{ de = "Nachts scheint der ___ am Himmel.", en = "At night the ___ shines in the sky.",
		answer = { de = "Mond", en = "moon" }, wrong = { de = { "Kühlschrank", "Teller", "Fisch" }, en = { "fridge", "plate", "fish" } } },
	{ de = "Ich putze mir die ___ mit der Zahnbürste.", en = "I brush my ___ with a toothbrush.",
		answer = { de = "Zähne", en = "teeth" }, wrong = { de = { "Fenster", "Bananen", "Wolken" }, en = { "windows", "bananas", "clouds" } } },
	{ de = "Der Vogel baut ein ___ im Baum.", en = "The bird builds a ___ in the tree.",
		answer = { de = "Nest", en = "nest" }, wrong = { de = { "Fahrrad", "Sofa", "Brot" }, en = { "bike", "sofa", "bread" } } },
	{ de = "Wenn es regnet, nehme ich einen ___ mit.", en = "When it rains, I take an ___.",
		answer = { de = "Regenschirm", en = "umbrella" }, wrong = { de = { "Kuchen", "Hammer", "Teddy" }, en = { "cake", "hammer", "teddy" } } },
	{ de = "Der Fisch schwimmt im ___.", en = "The fish swims in the ___.",
		answer = { de = "Wasser", en = "water" }, wrong = { de = { "Schrank", "Sand", "Ofen" }, en = { "cupboard", "sand", "oven" } } },
	{ de = "Im Kino schauen wir einen ___.", en = "At the cinema we watch a ___.",
		answer = { de = "Film", en = "movie" }, wrong = { de = { "Apfel", "Besen", "Socke" }, en = { "apple", "broom", "sock" } } },
	{ de = "Die Biene sammelt ___ für den Honig.", en = "The bee collects ___ for honey.",
		answer = { de = "Nektar", en = "nectar" }, wrong = { de = { "Nägel", "Kartoffeln", "Bücher" }, en = { "nails", "potatoes", "books" } } },
	{ de = "Mit der ___ fahren wir schnell auf der Schiene.", en = "We travel fast on the rails by ___.",
		answer = { de = "Bahn", en = "train" }, wrong = { de = { "Gabel", "Blume", "Mütze" }, en = { "fork", "flower", "hat" } } },
	{ de = "Der ___ ist der König der Tiere.", en = "The ___ is the king of the animals.",
		answer = { de = "Löwe", en = "lion" }, wrong = { de = { "Stuhl", "Keks", "Eimer" }, en = { "chair", "cookie", "bucket" } } },
	{ de = "Im Sommer ist es draußen ___.", en = "In summer it is ___ outside.",
		answer = { de = "warm", en = "warm" }, wrong = { de = { "eckig", "leise", "gestreift" }, en = { "square", "quiet", "striped" } } },
	{ de = "Zum Frühstück esse ich ein ___ mit Butter.", en = "For breakfast I eat ___ with butter.",
		answer = { de = "Brot", en = "toast" }, wrong = { de = { "Kissen", "Auto", "Lineal" }, en = { "pillow", "car", "ruler" } } },
	{ de = "Die Katze sagt ___.", en = "The cat says ___.",
		answer = { de = "Miau", en = "meow" }, wrong = { de = { "Tatü", "Kikeriki", "Ring-Ring" }, en = { "beep", "cock-a-doodle", "ring-ring" } } },
	{ de = "Im Freizeitpark fahre ich mit der ___.", en = "At the theme park I ride the ___.",
		answer = { de = "Achterbahn", en = "roller coaster" }, wrong = { de = { "Zahnpasta", "Gurke", "Heizung" }, en = { "toothpaste", "cucumber", "heater" } } },
	{ de = "Ein Jahr hat zwölf ___.", en = "A year has twelve ___.",
		answer = { de = "Monate", en = "months" }, wrong = { de = { "Beine", "Tassen", "Fenster" }, en = { "legs", "cups", "windows" } } },
}

local function shuffle(list)
	for i = #list, 2, -1 do
		local j = math.random(1, i)
		list[i], list[j] = list[j], list[i]
	end
	return list
end

-- 4 Auswahlmöglichkeiten mischen, Index der richtigen zurückgeben
local function withChoices(kind, question, answer, wrongList)
	local choices = { answer }
	for _, w in ipairs(wrongList) do
		table.insert(choices, w)
	end
	shuffle(choices)
	local correct = 1
	for i, c in ipairs(choices) do
		if c == answer then
			correct = i
		end
	end
	return { kind = kind, question = question, choices = choices, correct = correct }
end

local function mathQuestion()
	local op = math.random(1, 3)
	local a, b, result, sign
	if op == 1 then
		a = math.random(2, 60)
		b = math.random(1, 100 - a)
		result, sign = a + b, "+"
	elseif op == 2 then
		a = math.random(10, 99)
		b = math.random(1, a)
		result, sign = a - b, "−"
	else
		a = math.random(2, 10)
		b = math.random(2, 10)
		result, sign = a * b, "×"
	end
	-- Falsche Antworten in der Nähe der richtigen, alle verschieden und nicht negativ
	local used = { [result] = true }
	local wrong = {}
	local tries = 0
	while #wrong < 3 and tries < 50 do
		tries = tries + 1
		local offset = math.random(1, (op == 3) and 12 or 10) * ((math.random() < 0.5) and -1 or 1)
		local candidate = result + offset
		if candidate >= 0 and not used[candidate] then
			used[candidate] = true
			table.insert(wrong, tostring(candidate))
		end
	end
	return withChoices("math", a .. " " .. sign .. " " .. b .. " = ?", tostring(result), wrong)
end

local function sentenceQuestion(lang)
	local s = Quiz.Sentences[math.random(1, #Quiz.Sentences)]
	local l = (lang == "en") and "en" or "de"
	return withChoices("words", s[l], s.answer[l], s.wrong[l])
end

function Quiz.Generate(lang)
	if math.random() < 0.5 then
		return mathQuestion()
	end
	return sentenceQuestion(lang)
end

return Quiz
