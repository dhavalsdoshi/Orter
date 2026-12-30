namespace :collaborators do
  desc "The most live connections at once on each day"
  task peaks: :environment do
    peaks = Collaborators.peaks.sort.reverse
    puts peaks.any? ? peaks.map { |day, size| "#{day}  #{size}" } : "No live connections yet"
  end
end
