module Mailer::User
  extend self

  def choose_language_for(user)
    language = \
      user.language.try(:locale) \
        || Language.default_language.try(:locale)
    I18n.locale = language || I18n.default_locale
  end

  def remind(user, inventory_pool, reservations, visit_ids)
    choose_language_for(user)

    name = 'reminder'
    template = MailTemplate.get_template(inventory_pool,
                                         name,
                                         user.language)
    body =
      Liquid::Template
      .parse(template.body)
      .render(MailTemplate.liquid_variables_for_user(user,
                                                     inventory_pool,
                                                     reservations))

    user.email_addresses.each do |user_email|
      email = Email.create!(user_id: user.id,
                            to_address: user_email,
                            from_address: Mailer.from_address_for(inventory_pool),
                            subject: template.subject,
                            body: body,
                            template: name,
                            source_pool_id: inventory_pool.id)
      visit_ids.each { |visit_id| EmailVisit.create!(email: email, visit_id: visit_id) }
    end
  end

  def deadline_soon_reminder(user, inventory_pool, reservations, visit_ids)
    choose_language_for(user)

    name = 'deadline_soon_reminder'
    template = MailTemplate.get_template(inventory_pool,
                                         name,
                                         user.language)
    body =
      Liquid::Template
      .parse(template.body)
      .render(MailTemplate.liquid_variables_for_user(user,
                                                     inventory_pool,
                                                     reservations))

    user.email_addresses.each do |user_email|
      email = Email.create!(user_id: user.id,
                            to_address: user_email,
                            from_address: Mailer.from_address_for(inventory_pool),
                            subject: template.subject,
                            body: body,
                            template: name,
                            source_pool_id: inventory_pool.id)
      visit_ids.each { |visit_id| EmailVisit.create!(email: email, visit_id: visit_id) }
    end
  end

  def email(user, from, to, subject, body)
    Email.create!(user_id: user.id,
                  to_address: to,
                  from_address: from,
                  subject: "[leihs] #{subject}",
                  body: body)
  end
end
