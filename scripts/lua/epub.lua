-- Add a reading landmark to Pandoc's finished archive. Extract the same bytes
-- for review, keeping Pandoc's mimetype entry, spine and timestamps intact.
local input, tree, output = ...
local entries = pandoc.zip.Archive(pandoc.system.read_file(input)).entries
local found = false
for i, entry in ipairs(entries) do
	if entry.path == "EPUB/nav.xhtml" then
		local nav = entry:contents()
		local href = assert(nav:match('href="([^"]+#story)"'), "Missing EPUB story link")
		local item = '<li><a href="' .. href .. '" epub:type="bodymatter">Start of story</a></li>'
		local updated, count = nav:gsub('(<nav [^>]*epub:type="landmarks".-)(</ol>)', "%1  " .. item .. "\n  %2", 1)
		assert(count == 1, "Missing EPUB landmarks")
		entries[i] = pandoc.zip.Entry(entry.path, updated, entry.modtime)
		found = true
	end
end
assert(found, "Missing EPUB navigation")
local book = pandoc.zip.Archive(entries)
pandoc.system.with_working_directory(tree, function()
	book:extract()
end)
if output then
	pandoc.system.write_file(output, book:bytestring())
end
