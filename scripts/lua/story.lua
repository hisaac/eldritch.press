-- Read the same literal metadata for every format. The sidecar wins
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

function Div(block)
	if FORMAT == "typst" and block.attributes.align == "right" then
		local content = block.content
		content:insert(
			1,
			pandoc.RawBlock(
				"typst",
				"#block(width: 100%, breakable: false)[\n#set align(right)\n#set par(justify: false)"
			)
		)
		content:insert(pandoc.RawBlock("typst", "]"))
		return content
	end
end

local function chapter_break(block)
	return block.t == "Div" and block.classes:includes("chapter-break") and #block.content == 0
end

-- Pandoc splits EPUBs at level-one and level-two headings and uses their text in both
-- navigation documents. Keep the generated labels out of the reading text.
local function section_heading(number)
	local id = number == 1 and "story" or "story-" .. number
	return pandoc.Header(1, "Section " .. number, pandoc.Attr(id, { "story-section" }))
end

local function story_blocks(blocks, title)
	local result = pandoc.Blocks({})
	local section = 1
	for _, block in ipairs(blocks) do
		if chapter_break(block) then
			if FORMAT == "epub3" then
				section = section + 1
				result:insert(section_heading(section))
			end
			result:insert(HorizontalRule() or pandoc.HorizontalRule())
		else
			result:insert(block)
		end
	end
	if FORMAT == "epub3" then
		if section == 1 then
			result:insert(1, pandoc.Header(1, title, pandoc.Attr("story")))
		else
			-- Keep the display title inside Section 1 without starting another chapter.
			result:insert(1, pandoc.Div(pandoc.Plain(title), pandoc.Attr("story-title")))
			result:insert(1, section_heading(1))
		end
	end
	return result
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
	doc.blocks = story_blocks(doc.blocks, title)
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
		front:extend(doc.blocks)
		doc.blocks = front
	end
	return doc
end
