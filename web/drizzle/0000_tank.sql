CREATE TABLE readings (time INTEGER PRIMARY KEY, data TEXT NOT NULL);
--> statement-breakpoint
CREATE TABLE commands (id INTEGER PRIMARY KEY, action TEXT NOT NULL, expires INTEGER NOT NULL);
