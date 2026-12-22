# Nomark theme - hide emphasis markers, code backticks, link brackets,
# the <br> that breaks a table cell, and the backslashes of escapes and
# hard line breaks
pass_md+=(--cm 'emphasis_mark=sub{""}')
pass_md+=(--cm 'code_tick=sub{""}')
pass_md+=(--cm 'link_mark=sub{""}')
pass_md+=(--cm 'br_mark=sub{""}')
# omit has one value, and that of a theme before this one (clean) stays
[[ " ${md_config[*]:-} " == *" omit="* ]] || md_config+=(omit=escape)
