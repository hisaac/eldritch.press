-- The printed issue and the online transcription are distinct sources.
local months = {
	"January",
	"February",
	"March",
	"April",
	"May",
	"June",
	"July",
	"August",
	"September",
	"October",
	"November",
	"December",
}

local function original_date(book)
	for number, name in ipairs(months) do
		if name == book.issue then
			return string.format("%04d-%02d", book.published, number)
		end
	end
	-- Do not invent a single month for a combined or seasonal issue.
	return tostring(math.tointeger(book.published))
end

local function ornament()
	return pandoc.Div(pandoc.Plain("❦"), pandoc.Attr("", { "ornament" }, { ["aria-hidden"] = "true" }))
end

local function front(book)
	local year, month = book.edition:match("^(%d+)%-(%d+)$")
	local published = pandoc.Inlines({ pandoc.Emph(pandoc.Str(book.title)) })
	published:extend(pandoc.Inlines(" was first published in "))
	if book.publication then
		published:extend(pandoc.Inlines("the " .. book.issue .. " " .. math.tointeger(book.published) .. " issue of "))
		published:insert(pandoc.Emph(pandoc.Str(book.publication)))
	else
		published:insert(pandoc.Str(tostring(math.tointeger(book.published))))
	end
	published:insert(pandoc.Str("."))

	local blocks = pandoc.Blocks({
		pandoc.Para({ pandoc.Strong("Eldritch Press"), pandoc.LineBreak(), pandoc.Str(book.catalog) }),
		ornament(),
		pandoc.Para(published),
		pandoc.Para("This edition published by Eldritch Press in " .. months[tonumber(month)] .. " " .. year .. "."),
	})
	if book.source_url then
		local label = book.source_url:match("^https?://www%.hplovecraft%.com/") and "The H. P. Lovecraft Archive"
			or book.source_url
		blocks:insert(
			pandoc.Para({ pandoc.Str("Text sourced from "), pandoc.Link(label, book.source_url), pandoc.Str(".") })
		)
	end
	blocks:insert(pandoc.Para({
		pandoc.Str("Converted from Markdown to EPUB with "),
		pandoc.Link("Pandoc", "https://pandoc.org/"),
		pandoc.Str("."),
	}))
	blocks:insert(ornament())
	blocks:extend(pandoc.read(
		[[
Eldritch Press is an independent project by [Isaac Halvorson](https://hisaac.net/) dedicated to making literature in the public domain freely available in beautiful, accessible editions.

[eldritch.press](https://eldritch.press/)
]],
		"markdown"
	).blocks)
	return pandoc.Div(blocks, pandoc.Attr("", { "imprint" }))
end

-- Pandoc drops refinements on sources, so add the original issue and
-- its date to the package after Pandoc writes the edition metadata.
local function package_metadata(opf, book)
	local source = book.publication and (book.publication .. ", " .. book.issue) or (book.title .. ",")
	local citation = source .. " " .. math.tointeger(book.published)
	citation = citation:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;")
	local fields = {
		'<dc:source id="original">' .. citation .. "</dc:source>",
		'<meta refines="#original" property="dcterms:issued">' .. original_date(book) .. "</meta>",
	}
	local updated, count = opf:gsub("</dc:publisher>", function()
		return "</dc:publisher>\n    " .. table.concat(fields, "\n    ")
	end)
	assert(count == 1, "Expected a single EPUB publisher")
	return updated
end

return { front = front, package_metadata = package_metadata }
