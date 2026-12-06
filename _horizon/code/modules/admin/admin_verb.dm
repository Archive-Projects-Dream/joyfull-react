/client
	show_popup_menus = FALSE

ADMIN_VERB(open_arena_admin_menu, R_ADMIN, "Arena Control Panel", "Open Arena map settings and debug controls.", ADMIN_CATEGORY_GAME)
	GLOB.arena_admin_menu.ui_interact(user.mob)
	BLACKBOX_LOG_ADMIN_VERB("Arena Control Panel")

ADMIN_VERB(toggle_rightclickmenu, R_NONE, "Toggle Right Click Context Menu", "Allows you to right click.", ADMIN_CATEGORY_MAIN)
	user.toggle_rightclickmenu()

/client/proc/toggle_rightclickmenu()
	if(!holder)
		return

	if(!check_rights_for(src, R_VAREDIT))
		to_chat(src, span_warning("Only admins with var edit perms can use the right clicking menu."))
		return FALSE

	show_popup_menus = !show_popup_menus
	to_chat(src, span_warning("Right click context menu has been toggled [show_popup_menus ? "on" : "off"]."))
