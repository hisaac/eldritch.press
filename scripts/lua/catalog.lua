-- Build a template context from the validated books selected for this run.
function Meta()
	local books, numbers = {}, {}
	for line in io.lines(os.getenv("CATALOG")) do
		local book = pandoc.json.decode(line)
		if book.catalog then
			assert(not numbers[book.catalog], "Duplicate catalog number: " .. book.catalog)
			numbers[book.catalog] = true
		end
		table.insert(books, book)
	end
	table.sort(books, function(a, b)
		if a.author ~= b.author then
			return a.author < b.author
		end
		local left, right = pandoc.text.lower(a.title), pandoc.text.lower(b.title)
		if left == right then
			return a.key < b.key
		end
		return left < right
	end)

	local authors = {}
	local author
	for _, book in ipairs(books) do
		if not author or author.name ~= book.author then
			author = { name = book.author, stories = {} }
			table.insert(authors, author)
		end
		table.insert(author.stories, {
			title = book.title,
			href = book.key .. "/web/index.html",
			year = tostring(math.tointeger(book.published)),
		})
	end
	return { authors = authors, title = "Eldritch Press" }
end
