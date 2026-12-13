-- Read the same literal metadata for HTML, EPUB and Typst. The sidecar wins
-- over any front matter in the story itself.

function HorizontalRule()
	if FORMAT == "typst" then
		return pandoc.RawBlock("typst", "#scene-break()")
	elseif FORMAT == "epub3" or FORMAT == "html5" then
		-- Keep the ornament visible even when the reader substitutes its own styles.
		return pandoc.Div(
			pandoc.Plain({ pandoc.Str("∗ ∗ ∗") }),
			pandoc.Attr("", { "scene-break" }, { role = "separator" })
		)
	end
end

function Pandoc(doc)
	local book = pandoc.json.decode(os.getenv("BOOK"))
	local lang = book.language
	if lang == nil then
		lang = "en"
	end
	local function required(value, field)
		assert(type(value) == "string" and value:match("%S"), field .. " must be a non-empty string")
		return pandoc.MetaInlines({ pandoc.Str(value) })
	end
	local title = required(book.title, "title")
	doc.meta = pandoc.Meta({
		title = title,
		author = required(book.author, "author"),
		lang = required(lang, "language"),
	})
	assert(type(book.published) == "number" and math.tointeger(book.published), "published must be an integer year")

	if FORMAT == "typst" then
		doc.meta["lang-literal"] = pandoc.MetaInlines({ pandoc.RawInline("typst", pandoc.json.encode(lang)) })
		doc.meta["author-literal"] = pandoc.MetaInlines({ pandoc.RawInline("typst", pandoc.json.encode(book.author)) })
	elseif FORMAT == "epub3" then
		doc.meta.identifier = "https://eldritch.press/" .. book.key .. "/"
		local front = pandoc.Blocks({
			pandoc.Header(1, "About this edition", pandoc.Attr("editorial", {}, { ["epub:type"] = "frontmatter" })),
			pandoc.Para("Originally published in " .. math.tointeger(book.published) .. "."),
		})
		local notes = pandoc.path.directory(PANDOC_STATE.input_files[1]) .. "/editorial.md"
		if pandoc.path.exists(notes) then
			front:extend(pandoc.read(pandoc.system.read_file(notes), "markdown").blocks)
		end
		front:insert(pandoc.Header(1, title, pandoc.Attr("story")))
		front:extend(doc.blocks)
		doc.blocks = front
	end
	return doc
end
