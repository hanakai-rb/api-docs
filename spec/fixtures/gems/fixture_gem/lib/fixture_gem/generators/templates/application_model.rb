# frozen_string_literal: true

# A generator template: a file the gem copies into an app, not part of the
# gem's API. The extractor must not give it a page.
class ApplicationModel
  # Template code with a public method, so it would get a page if parsed.
  def save
  end
end
