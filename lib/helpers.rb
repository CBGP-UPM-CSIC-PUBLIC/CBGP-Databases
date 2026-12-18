module MyHelpers
  def logged_in?
    session[:username]
  end

  def current_user
    session[:username]
  end

  def scss(template, options = {})
    # Render SCSS using Compass
    Compass.sass_engine_options[:load_paths] ||= []
    Compass.sass_engine_options[:load_paths] << File.join(settings.root, 'stylesheets')
    render :scss, template, options
  end

  def extract_date(value)
    if value.respond_to?(:to_s)
      value.to_s # Handle string or other objects with to_s
    else
      '' # Default to empty if no valid date
    end
  end

  # helper
  # only_fields (a Set of questionclasses) limits the questionnaire to those
  # fields - see search_field_restriction. A restricted one is built fresh: the
  # cache is keyed by form and language only, so it must not hold a variant.
  def generate_questionnaire(questionnaire_type:, only_fields: nil)
    return Questionnaire.new(questionnaire_type: questionnaire_type, only_fields: only_fields) if only_fields

    Questionnaire.get_cached(questionnaire_type: questionnaire_type) # OPTIMIZATION: Use cache instead of new()
  end

  def to_plain_hash(obj) # used to rerun seearches with the same parameters
    case obj
    when Hash
      obj.transform_values { |v| to_plain_hash(v) }
    when Array
      obj.map { |v| to_plain_hash(v) }
    else
      obj
    end
  end

  def _send_notification(to:, subject:, message:)
    Pony.mail({
                to: to,
                from: NOTIFY_FROM,
                subject: subject,
                body: message,
                via: :smtp,
                via_options: {
                  address: NOTIFY_SMTP_ADDRESS,
                  port: NOTIFY_SMTP_PORT,
                  enable_starttls_auto: NOTIFY_SMTP_STARTTLS,
                  user_name: NOTIFY_UN,
                  password: NOTIFY_PW,
                  authentication: NOTIFY_SMTP_AUTH
                }
              })
  end
  # Named form (not the bare `module_function` mode-setter, which would
  # also silently flip the visibility of every method defined after it,
  # if any were added below): converts only this one method
  # into both a private instance method wherever MyHelpers is mixed in
  # (Sinatra's `helpers MyHelpers`, unchanged from before) AND a public
  # singleton method callable as MyHelpers._send_notification(...) from a
  # plain Ruby class with no request/helpers context - needed by
  # CBGP::Triggers::EmailTrigger (lib/triggers.rb), which fires outside any
  # Sinatra route. Every email the application sends is an ontology trigger,
  # so to: always comes from TRIGGER_RECIPIENTS.
  module_function :_send_notification
end
