Feature: Availability example

  Example data and screenshots for the wiki page "Availability".

  Background:
    Given personas dump is loaded
    And today is the example date
    And "basic data" file is loaded
    And eval "@user = Example.instance_eval { @inventory_manager }"
    And the user uses English
    And I visit "/"
    And I am logged in as the user

  @availability_example
  Scenario: Basic
    When I print the availability changes after each reservation
    And I visit the old timeline for the model
    Then I save a screenshot "model_timeline"

  @availability_example
  Scenario: Soft overbooking
    Given "soft overbooking" file is loaded
    When I print the availability changes
    And I visit the old timeline for the model
    Then I save a screenshot "soft_overbooking_timeline"

  @availability_example
  Scenario: Hard overbooking
    Given "hard overbooking" file is loaded
    When I print the availability changes
    And I visit the old timeline for the model
    Then I save a screenshot "hard_overbooking_timeline"

  @availability_example
  Scenario: Pickup location
    Given "pickup location" file is loaded
    When I print the availability changes
    And I visit the old timeline for the model
    Then I save a screenshot "pickup_location_timeline"
