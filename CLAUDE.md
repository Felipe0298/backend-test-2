# Room Reservations - Technical Test

## Tech Stack

- **Rails 8** (API mode)
- **SQLite** (already configured)
- **RSpec** + **FactoryBot** + **Shoulda Matchers**

## Commands

```bash
bundle exec rspec                          # Run tests
bundle exec rspec spec/models/reservation_spec.rb  # Run specific test
bundle exec rspec --format documentation   # Detailed output
rails server                               # Start server
rails console                              # Console
```

## Development Principles

- **TDD is mandatory**: Always write tests FIRST before any implementation code. No exceptions. Red → Green → Refactor cycle.
- **SOLID**: Follow Single Responsibility, Open/Closed, Liskov Substitution, Interface Segregation, and Dependency Inversion principles.
- **DRY**: Don't Repeat Yourself. Extract shared logic when duplication appears.
- **Design Patterns**: Apply design patterns where they fit naturally (Service Objects, Form Objects, Query Objects, etc.). Don't force patterns where they aren't needed.

## Workflow

- The work is divided into **7 BRs** (Business Requirements).
- Each BR must be completed and validated by the user before moving to the next one.
- No BR can be skipped or worked on out of order without explicit approval.