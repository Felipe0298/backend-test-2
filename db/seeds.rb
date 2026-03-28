puts "Seeding database..."

# --- Users ---
admin = User.find_or_create_by!(email: "admin@meetingrooms.com") do |u|
  u.name = "Alice Admin"
  u.department = "Management"
  u.max_capacity_allowed = 10
  u.is_admin = true
end

john = User.find_or_create_by!(email: "john@meetingrooms.com") do |u|
  u.name = "John Engineer"
  u.department = "Engineering"
  u.max_capacity_allowed = 10
  u.is_admin = false
end

jane = User.find_or_create_by!(email: "jane@meetingrooms.com") do |u|
  u.name = "Jane Designer"
  u.department = "Design"
  u.max_capacity_allowed = 4
  u.is_admin = false
end

busy = User.find_or_create_by!(email: "busy@meetingrooms.com") do |u|
  u.name = "Bob Busy"
  u.department = "Sales"
  u.max_capacity_allowed = 10
  u.is_admin = false
end

puts "  Created #{User.count} users"

# --- Rooms ---
small = Room.find_or_create_by!(name: "Huddle Room") do |r|
  r.capacity = 4
  r.has_projector = false
  r.has_video_conference = false
  r.floor = 1
end

medium = Room.find_or_create_by!(name: "Conference A") do |r|
  r.capacity = 10
  r.has_projector = true
  r.has_video_conference = false
  r.floor = 1
end

large = Room.find_or_create_by!(name: "Board Room") do |r|
  r.capacity = 20
  r.has_projector = true
  r.has_video_conference = true
  r.floor = 2
end

executive = Room.find_or_create_by!(name: "Executive Suite") do |r|
  r.capacity = 6
  r.has_projector = false
  r.has_video_conference = true
  r.floor = 3
end

puts "  Created #{Room.count} rooms"

# --- Reservations ---
monday = Time.zone.now.next_occurring(:monday)

# Bob Busy: 3 active reservations (BR5 - limit reached)
[9, 10, 11].each_with_index do |hour, i|
  Reservation.find_or_create_by!(
    user: busy,
    room: medium,
    title: "Bob's meeting ##{i + 1}",
    starts_at: monday.change(hour: hour),
    ends_at: monday.change(hour: hour + 1)
  )
end

# Admin booking large room (BR4 - admin bypasses capacity)
Reservation.find_or_create_by!(
  user: admin,
  room: large,
  title: "All-hands meeting",
  starts_at: monday.change(hour: 14),
  ends_at: monday.change(hour: 16)
)

# John normal reservation
Reservation.find_or_create_by!(
  user: john,
  room: small,
  title: "1-on-1 sync",
  starts_at: monday.change(hour: 9),
  ends_at: monday.change(hour: 10)
)

# Cancelled reservation (demonstrates cancelled_at)
cancelled = Reservation.find_or_create_by!(
  user: john,
  room: medium,
  title: "Cancelled sprint review",
  starts_at: (monday + 1.day).change(hour: 10),
  ends_at: (monday + 1.day).change(hour: 11)
)
cancelled.update_column(:cancelled_at, Time.zone.now) if cancelled.cancelled_at.nil?

puts "  Created #{Reservation.count} reservations (#{Reservation.active.count} active, #{Reservation.where.not(cancelled_at: nil).count} cancelled)"

puts ""
puts "=== Seed Summary ==="
puts ""
puts "Users:"
User.all.each do |u|
  role = u.is_admin? ? "ADMIN" : "regular (max_capacity: #{u.max_capacity_allowed})"
  puts "  - #{u.name} (#{u.email}) [#{role}]"
end
puts ""
puts "Rooms:"
Room.all.each do |r|
  equipment = []
  equipment << "projector" if r.has_projector
  equipment << "video" if r.has_video_conference
  equip_str = equipment.any? ? " | #{equipment.join(', ')}" : ""
  puts "  - #{r.name} (capacity: #{r.capacity}, floor: #{r.floor}#{equip_str})"
end
puts ""
puts "Reservations:"
Reservation.includes(:user, :room).order(:starts_at).each do |r|
  status = r.cancelled_at? ? "CANCELLED" : "active"
  puts "  - [#{status}] #{r.title} | #{r.room.name} | #{r.user.name} | #{r.starts_at.strftime('%a %m/%d %H:%M')}-#{r.ends_at.strftime('%H:%M')}"
end
puts ""
puts "=== Try these scenarios ==="
puts ""
puts "BR1 (overlap):     POST room_id=#{medium.id}, 9:00-10:00 Mon  -> 422 (Bob has it)"
puts "BR2 (max 4h):      POST any room, 9:00-14:00               -> 422"
puts "BR3 (biz hours):   POST any room, 18:00-19:00              -> 422"
puts "BR4 (capacity):    POST user_id=#{jane.id}, room_id=#{medium.id} (cap 10 > jane's 4) -> 422"
puts "BR5 (limit 3):     POST user_id=#{busy.id}, any room       -> 422 (already has 3)"
puts "BR6 (cancel <60m): PATCH cancel reservation starting soon  -> 422"
puts "BR7 (recurring):   POST recurring='weekly', recurring_until=... -> creates series"
puts ""
puts "Done!"
