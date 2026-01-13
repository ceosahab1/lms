import frappe

# Enable LMS website routes
frappe.connect(site='lms.localhost')

# Set website settings to enable LMS routes
website_settings = frappe.get_single('Website Settings')
website_settings.home_page = 'courses'
website_settings.save()

# Enable portal settings
portal_settings = frappe.get_single('Portal Settings')
portal_settings.enable_signup = 1
portal_settings.save()

print("LMS routes configured successfully")
frappe.db.commit()