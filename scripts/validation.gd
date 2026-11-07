class_name AccountValidation
extends RefCounted

static func validate_registration(username: String, email: String, password: String, confirm: String) -> String:
	var name_re := RegEx.new()
	name_re.compile("^[A-Za-z0-9_]{3,16}$")
	if name_re.search(username) == null:
		return "Username must be 3–16 letters, numbers or underscores."
	var mail_re := RegEx.new()
	mail_re.compile("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$")
	if mail_re.search(email) == null:
		return "Enter a valid email address."
	if password.length() < 8:
		return "Password must contain at least 8 characters."
	if password.length() > 128:
		return "Password must be 128 characters or fewer."
	if password != confirm:
		return "The passwords do not match."
	return ""
