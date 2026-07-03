# Calamares installer stub — openubuntu
#
# This is a minimal starting point. Full Calamares integration requires:
#   1. Install calamares package (see config/packages/optional.txt)
#   2. Copy this tree to /etc/calamares in the chroot during branding
#   3. Customize partitions, branding slideshow, and locale modules
#
# Alternative: use Ubiquity (ubiquity + ubiquity-frontend-kde) for a
# Kubuntu-like installer experience at the cost of a much larger ISO.
#
# Documentation: https://calamares.io/docs/

---
# config/calamares/settings.conf (excerpt — not a full config)
modules-search: [ local ]

instances:
- id:       welcome
  module:   welcome
- id:       locale
  module:   locale
- id:       partition
  module:   partition
- id:       users
  module:   users
- id:       finished
  module:   finished

sequence:
- show:     welcome
- show:     locale
- show:     partition
- show:     users
- show:     finished

branding: openubuntu
