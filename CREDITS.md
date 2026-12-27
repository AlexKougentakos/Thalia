# Credits

`tv-app/` is a modified version of **Noonix TV** by dzeliks: https://github.com/dzeliks/noonix-tv, GPL-3.0,
taken at commit `c9749e07141e10e3dc895ca0ac7ab8d37314d197` (21 December 2026).

Changed by us, from 25 December 2026: phone remote and its page, typing from the phone, subtitle controls, Real-Debrid
as a library, and support for older graphics chips and Debian 13. See the exact changes with
`git diff $(git rev-list --max-parents=0 HEAD) -- tv-app`.

The phone app also carries artwork by others (`phone-app/art/`, put into the page by `build.py`):
language flags from **circle-flags** by HatScripts (MIT, licence next to them) and logo shapes from **Simple Icons** (CC0).
The logos of Real-Debrid, OpenSubtitles, Torrentio, Comet, MediaFusion, TorrentsDB, TorBox, Stremio, TMDB and the others belong
to their owners and only show which service is meant; none of them is behind or endorses this project.

The TV pictures in the README are Noonix TV's own. The films in the phone pictures are the open movies of the **Blender Foundation**
and **Blender Studio** (CC BY), with posters and details from **TMDB**. This project uses the TMDB API but is not endorsed or
certified by TMDB.
