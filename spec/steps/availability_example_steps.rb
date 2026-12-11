require_relative 'shared/common_steps'
require_relative 'shared/login_steps'
require_relative 'shared/personas_dump_steps'

module Spec
  module AvailabilityExampleSteps
    include ::Spec::CommonSteps
    include ::Spec::LoginSteps
    include ::Spec::PersonasDumpSteps

    DIR_PATH = \
      '../documentation/sources/business_logic/availability_example'.freeze

    # "today" of the example output in the wiki
    EXAMPLE_TODAY = '2027-06-30T12:00:00+02:00'.freeze

    step 'today is the example date' do
      Timecop.travel(Time.parse(EXAMPLE_TODAY))
    end

    step ':name file is loaded' do |name|
      load "#{DIR_PATH}/#{name.tr(' ', '_')}.rb"
    end

    step 'eval :code' do |code|
      eval code
    end

    step 'I print the availability changes' do
      model, pool = Example.instance_eval { [@model, @pool] }
      puts "\n#{format_changes(model.availability_in(pool).changes)}"
    end

    step 'I print the availability changes after each reservation' do
      model, pool = Example.instance_eval { [@model, @pool] }
      ids = %i[@r1 @r2 @r3 @r4].map { |v| Example.instance_variable_get(v).id }
      (0..ids.size).each do |n|
        changes = model.availability_in(pool, exclude_reservations: ids.drop(n))
                       .changes
        puts "\n### after #{n} reservation(s)\n#{format_changes(changes)}"
      end
    end

    step 'the user uses English' do
      @user.update!(language_locale: 'en-GB')
    end

    step 'I visit the old timeline for the model' do
      page.current_window.resize_to(1600, 1000)
      visit timeline_path.sub(%r{/timeline$}, '/old_timeline')
      sleep 2
      fit_window_height_to_content
    end

    step 'I save a screenshot :name' do |name|
      page.save_screenshot(File.expand_path("#{DIR_PATH}/#{name}.png"))
    end

    private

    def fit_window_height_to_content
      content_height, chrome_height = page.evaluate_script(<<~JS)
        [Math.ceil(Math.max(...Array.from(document.body.children)
                     .map(e => e.getBoundingClientRect().bottom))) + 10,
         window.outerHeight - window.innerHeight]
      JS
      page.current_window.resize_to(1600, content_height + chrome_height)
      sleep 1
    end

    def timeline_path
      ['/manage/',
       Example.instance_eval { @pool.id },
       '/models/',
       Example.instance_eval { @model.id },
       '/timeline'].join
    end

    def format_changes(changes)
      labels = reservation_labels
      groups = EntitlementGroup.where(id: changes.values.flat_map(&:keys))
                               .pluck(:id, :name).to_h
      rows = changes.sort.map do |date, allocations|
        allocs = allocations.sort_by { |g, _| groups[g] || 'zzz' }.map do |g, a|
          name = g ? groups[g].downcase.tr(' ', '_').inspect : 'nil'
          res = a[:running_reservations].map { |id| labels[id] }
          "#{name}=>{:in_quantity=>#{a[:in_quantity]}, " \
            ":running_reservations=>#{res.inspect}}"
        end
        "#{date.strftime('%a, %d %b %Y')}=>\n  {#{allocs.join(",\n   ")}}"
      end
      "{#{rows.join(",\n ")}}"
    end

    def reservation_labels
      Example.instance_variables.grep(/^@r\d+$/).map do |var|
        r = Example.instance_variable_get(var)
        user = r.user.lastname
        [r.id, "#{var} (user_#{user})"]
      end.to_h
    end
  end
end

RSpec.configure do |config|
  config.include Spec::AvailabilityExampleSteps, availability_example: true
end
