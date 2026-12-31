-- Adjust Pandoc's front matter and landmarks before extracting or packaging.
-- Keep its cover, unique identifier, story links and entry timestamps intact.
local input, tree, output = ...
local entries = pandoc.zip.Archive(pandoc.system.read_file(input)).entries
local metadata = pandoc.json.decode(os.getenv("BOOK"))
-- Pandoc always places the automatic title page first after the cover.
-- Move it past the imprint in both the spine and the legacy navigation.
local function imprint_first(xml, title, imprint)
	local updated, count = xml:gsub("(" .. title .. ")(%s*)(" .. imprint .. ")", "%3%2%1", 1)
	assert(count == 1, "Expected the EPUB title page immediately before the imprint")
	return updated
end

-- Keep Pandoc's nested TOC, but skip the synthetic story heading when
-- a chapter starts immediately. Never discard prose or an epigraph.
local function remove_title_only_page(nav)
	local chapter, first = nav:match('href="text/(ch%d+)%.xhtml#story".-href="(text/ch%d+%.xhtml#[^"]+)"')
	if not chapter then
		return
	end
	for i, entry in ipairs(entries) do
		if entry.path == "EPUB/text/" .. chapter .. ".xhtml" then
			if
				not entry
					:contents()
					:match('<body[^>]*>%s*<section id="story" class="level1">%s*<h1>[^<]+</h1>%s*</section>%s*</body>')
			then
				return
			end
			table.remove(entries, i)
			break
		end
	end
	for i, entry in ipairs(entries) do
		local updated
		if entry.path == "EPUB/content.opf" then
			updated = entry:contents():gsub(' *<item id="' .. chapter .. '_xhtml"[^>]*/>\n?', "")
			updated = updated:gsub(' *<itemref idref="' .. chapter .. '_xhtml"[^>]*/>\n?', "")
		elseif entry.path == "EPUB/nav.xhtml" or entry.path == "EPUB/toc.ncx" then
			updated = entry:contents():gsub("text/" .. chapter .. '%.xhtml#story"', function()
				return first .. '"'
			end)
		end
		if updated then
			entries[i] = pandoc.zip.Entry(entry.path, updated, entry.modtime)
		end
	end
end

local navigation, package_found
for i, entry in ipairs(entries) do
	if entry.path == "EPUB/content.opf" and metadata.catalog then
		local updated = dofile("scripts/lua/imprint.lua").package_metadata(entry:contents(), metadata)
		updated =
			imprint_first(updated, '<itemref idref="title_page_xhtml"[^>]*/>', '<itemref idref="ch001_xhtml"[^>]*/>')
		entries[i] = pandoc.zip.Entry(entry.path, updated, entry.modtime)
		package_found = true
	elseif entry.path == "EPUB/toc.ncx" and metadata.catalog then
		local updated = imprint_first(
			entry:contents(),
			'<navPoint [^>]*>%s*<navLabel>.-</navLabel>%s*<content src="text/title_page%.xhtml" />%s*</navPoint>',
			'<navPoint [^>]*>%s*<navLabel>.-</navLabel>%s*<content src="text/ch001%.xhtml#editorial" />%s*</navPoint>'
		)
		entries[i] = pandoc.zip.Entry(entry.path, updated, entry.modtime)
	elseif entry.path == "EPUB/text/ch001.xhtml" and metadata.catalog then
		-- Keep the split heading as the document and navigation title only.
		local page = entry:contents():gsub("<title>.-</title>", "<title>Imprint</title>", 1)
		page = page:gsub('<body epub:type="bodymatter">', '<body epub:type="frontmatter">', 1)
		local updated, count = page:gsub("<h1>Imprint</h1>\n?", "", 1)
		assert(count == 1, "Missing imprint heading")
		entries[i] = pandoc.zip.Entry(entry.path, updated, entry.modtime)
	elseif entry.path == "EPUB/nav.xhtml" then
		local nav = entry:contents()
		local href = assert(nav:match('href="([^"]+#story)"'), "Missing EPUB story link")
		local item = '<li><a href="' .. href .. '" epub:type="bodymatter">Start of story</a></li>'
		local updated, count = nav:gsub('(<nav [^>]*epub:type="landmarks".-)(</ol>)', "%1  " .. item .. "\n  %2", 1)
		assert(count == 1, "Missing EPUB landmarks")
		entries[i] = pandoc.zip.Entry(entry.path, updated, entry.modtime)
		navigation = updated
	end
end
assert(not metadata.catalog or package_found, "Missing EPUB package metadata")
remove_title_only_page(assert(navigation, "Missing EPUB navigation"))
local book = pandoc.zip.Archive(entries)
pandoc.system.with_working_directory(tree, function()
	book:extract()
end)
if output then
	pandoc.system.write_file(output, book:bytestring())
end
