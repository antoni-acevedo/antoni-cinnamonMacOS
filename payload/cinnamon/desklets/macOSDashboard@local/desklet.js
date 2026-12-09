const GLib = imports.gi.GLib;
const St = imports.gi.St;
const Soup = imports.gi.Soup;
const Desklet = imports.ui.desklet;

const WEATHER_URL = 'https://api.open-meteo.com/v1/forecast?latitude=7.882&longitude=-76.625&current=temperature_2m,relative_humidity_2m,apparent_temperature,weather_code&timezone=America%2FBogota';
const WIDGET_TEXT_GAP = 10;
const WHITE = 'color: #fff; text-shadow: 0 1px 5px rgba(0,0,0,0.95);';
const SOFT_WHITE = 'color: rgba(255,255,255,0.88); text-shadow: 0 1px 5px rgba(0,0,0,0.95);';
const GOLD = 'color: #ffd34e; text-shadow: 0 1px 5px rgba(0,0,0,0.95);';

function text(value, style) {
    return new St.Label({ text: value, style: style, x_align: St.Align.START });
}

function stack(gap) {
    return new St.BoxLayout({ vertical: true, x_align: St.Align.START, style: 'spacing: ' + gap + 'px; background-color: transparent; padding: 0;' });
}

class MacWidgets extends Desklet.Desklet {
    constructor(metadata, deskletId) {
        super(metadata, deskletId);
        this._id = Number(deskletId);
        this._destroyed = false;
        this._timerIds = [];
        this._lastCpu = null;
        this.setHeader('');
        this._build();
        this._refresh();

        if (this._id === 2) {
            this._weatherSession = new Soup.Session();
            this._updateWeather();
            this._timerIds.push(GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 1, () => {
                if (!this._destroyed) this._updateSystem();
                return GLib.SOURCE_REMOVE;
            }));
            this._timerIds.push(GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 900, () => {
                if (!this._destroyed) this._updateWeather();
                return !this._destroyed;
            }));
        }

        this._timerIds.push(GLib.timeout_add_seconds(GLib.PRIORITY_DEFAULT, 30, () => {
            if (!this._destroyed) this._refresh();
            return !this._destroyed;
        }));
    }

    _build() {
        const root = stack(WIDGET_TEXT_GAP);
        if (this._id === 1) {
            this._date = text('', 'font-size: 27px; font-weight: bold; text-align: left; ' + WHITE);
            this._time = text('', 'font-size: 116px; font-weight: bold; text-align: left; ' + WHITE);
            root.add_child(this._date);
            root.add_child(this._time);
        } else if (this._id === 2) {
            this._cpu = text('CPU  —', 'font-size: 22px; font-weight: bold; ' + WHITE);
            this._ram = text('RAM  —', 'font-size: 22px; font-weight: bold; ' + WHITE);
            this._weatherPlace = text('APARTADÓ, ANTIOQUIA', 'font-size: 14px; font-weight: bold; ' + GOLD);
            this._weatherCondition = text('Consultando el clima…', 'font-size: 17px; ' + WHITE);
            this._weatherDetails = text('', 'font-size: 17px; ' + WHITE);
            root.add_child(this._cpu);
            root.add_child(this._ram);
            root.add_child(this._weatherPlace);
            root.add_child(this._weatherCondition);
            root.add_child(this._weatherDetails);
        } else if (this._id === 3) {
            root.add_child(text('UNIDADES', 'font-size: 15px; font-weight: bold; ' + WHITE));
            this._diskName = text('Leyendo almacenamiento…', 'font-size: 15px; ' + SOFT_WHITE);
            this._diskUsage = text('', 'font-size: 15px; ' + SOFT_WHITE);
            root.add_child(this._diskName);
            root.add_child(this._diskUsage);
        } else {
            this._monthOffset = 0;
            const header = new St.BoxLayout({ width: 280, height: 32, style: 'spacing: 0; background-color: transparent;' });
            this._previousMonth = this._calendarArrow('‹');
            const titleSlot = new St.Bin({ width: 216, height: 32, x_align: St.Align.MIDDLE, y_align: St.Align.MIDDLE });
            this._calendarTitle = new St.Label({ text: '', x_align: St.Align.MIDDLE, y_align: St.Align.MIDDLE, style: 'font-size: 17px; font-weight: bold; text-align: center; ' + WHITE });
            titleSlot.set_child(this._calendarTitle);
            this._nextMonth = this._calendarArrow('›');
            header.add_child(this._previousMonth);
            header.add_child(titleSlot);
            header.add_child(this._nextMonth);
            this._previousMonth.connect('clicked', () => {
                this._monthOffset--;
                this._updateCalendar(GLib.DateTime.new_now_local());
            });
            this._nextMonth.connect('clicked', () => {
                this._monthOffset++;
                this._updateCalendar(GLib.DateTime.new_now_local());
            });

            const weekdays = new St.BoxLayout({ style: 'width: 280px; spacing: 8px; background-color: transparent;' });
            ['Mo', 'Tu', 'We', 'Th', 'Fr', 'Sa', 'Su'].forEach(day => {
                weekdays.add_child(this._calendarCell(day, 'font-size: 13px; font-weight: bold; ' + SOFT_WHITE, false));
            });
            this._calendarGrid = stack(WIDGET_TEXT_GAP);
            root.add_child(header);
            root.add_child(weekdays);
            root.add_child(this._calendarGrid);
        }

        this.setContent(root);
        // Older Cinnamon releases may ignore metadata's prevent-decorations
        // flag. The plain desklet class avoids the theme's opaque border style.
        this.content.style_class = 'desklet';
        this.content.set_style('background-color: transparent; border: none; padding: 0;');
    }

    _refresh() {
        const now = GLib.DateTime.new_now_local();
        if (this._id === 1) {
            const weekday = ['SUNDAY', 'MONDAY', 'TUESDAY', 'WEDNESDAY', 'THURSDAY', 'FRIDAY', 'SATURDAY'][now.get_day_of_week() % 7];
            const month = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'][now.get_month() - 1];
            this._date.set_text(weekday + '  ' + String(now.get_day_of_month()).padStart(2, '0') + ' ' + month);
            this._time.set_text(now.format('%I:%M').replace(/^0/, ''));
        } else if (this._id === 2) {
            this._updateSystem();
        } else if (this._id === 3) {
            this._updateDisk();
        } else {
            this._updateCalendar(now);
        }
    }

    _updateCalendar(now) {
        const firstOfThisMonth = GLib.DateTime.new_local(now.get_year(), now.get_month(), 1, 12, 0, 0);
        const first = firstOfThisMonth.add_months(this._monthOffset);
        const year = first.get_year();
        const month = first.get_month();
        const next = month === 12 ? GLib.DateTime.new_local(year + 1, 1, 1, 12, 0, 0) : GLib.DateTime.new_local(year, month + 1, 1, 12, 0, 0);
        const daysInMonth = next.add_days(-1).get_day_of_month();
        const weekOffset = first.get_day_of_week() - 1;
        const weeks = Math.ceil((weekOffset + daysInMonth) / 7);
        const start = first.add_days(-weekOffset);
        const monthNames = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
        this._calendarTitle.set_text(monthNames[month - 1] + ' ' + year);

        this._calendarGrid.get_children().forEach(child => child.destroy());
        for (let week = 0; week < weeks; week++) {
            const row = new St.BoxLayout({ style: 'width: 280px; spacing: 8px; background-color: transparent;' });
            for (let weekday = 0; weekday < 7; weekday++) {
                const date = start.add_days(week * 7 + weekday);
                const isCurrentMonth = date.get_month() === month;
                const isToday = this._monthOffset === 0 && isCurrentMonth && date.get_day_of_month() === now.get_day_of_month();
                const color = isToday ? 'color: #181818; font-weight: bold;' : (isCurrentMonth ? SOFT_WHITE : 'color: rgba(255,255,255,0.42);');
                row.add_child(this._calendarCell(String(date.get_day_of_month()), 'font-size: 14px; ' + color, isToday));
            }
            this._calendarGrid.add_child(row);
        }
    }

    _calendarArrow(symbol) {
        const button = new St.Button({ width: 32, height: 32, x_align: St.Align.MIDDLE, y_align: St.Align.MIDDLE,
            style: 'padding: 0; background-color: transparent; border: none;' });
        button.set_child(new St.Label({ text: symbol, x_align: St.Align.MIDDLE, y_align: St.Align.MIDDLE,
            style: 'font-size: 26px; text-align: center; ' + WHITE }));
        return button;
    }

    _calendarCell(value, style, selected) {
        const cell = new St.Bin({ width: 32, height: 32, x_align: St.Align.MIDDLE, y_align: St.Align.MIDDLE,
            style: selected ? 'background-color: #ffffff; border-radius: 16px;' : 'background-color: transparent;' });
        cell.set_child(new St.Label({ text: value, x_align: St.Align.MIDDLE, y_align: St.Align.MIDDLE, style: style + ' text-align: center;' }));
        return cell;
    }

    _readCpu() {
        const [ok, bytes] = GLib.file_get_contents('/proc/stat');
        if (!ok) return null;
        const values = imports.byteArray.toString(bytes).split('\n')[0].trim().split(/\s+/).slice(1).map(Number);
        const idle = values[3] + (values[4] || 0);
        const total = values.reduce((sum, value) => sum + value, 0);
        const usage = this._lastCpu ? Math.round(100 * (1 - (idle - this._lastCpu.idle) / (total - this._lastCpu.total))) : null;
        this._lastCpu = { idle: idle, total: total };
        return usage;
    }

    _updateSystem() {
        const cpu = this._readCpu();
        if (cpu !== null) this._cpu.set_text('CPU   ' + cpu + '%');
        const [ok, bytes] = GLib.file_get_contents('/proc/meminfo');
        if (!ok) return;
        const contents = imports.byteArray.toString(bytes);
        const totalMatch = contents.match(/^MemTotal:\s+(\d+)/m);
        const freeMatch = contents.match(/^MemAvailable:\s+(\d+)/m);
        if (totalMatch && freeMatch) {
            const total = Number(totalMatch[1]);
            const used = total - Number(freeMatch[1]);
            this._ram.set_text('RAM   ' + Math.round(100 * used / total) + '%  (' + (used / 1048576).toFixed(1) + ' / ' + (total / 1048576).toFixed(1) + ' GB)');
        }
    }

    _updateDisk() {
        try {
            const [success, output] = GLib.spawn_command_line_sync('df -hP /');
            if (!success) throw new Error('df failed');
            const lines = imports.byteArray.toString(output).trim().split('\n');
            const fields = lines[lines.length - 1].trim().split(/\s+/);
            this._diskName.set_text('Sistema');
            this._diskUsage.set_text(fields[4] + ' usado  ·  ' + fields[3] + ' libre');
        } catch (e) {
            this._diskName.set_text('Almacenamiento no disponible');
            this._diskUsage.set_text('');
        }
    }

    _updateWeather() {
        const message = Soup.Message.new('GET', WEATHER_URL);
        this._weatherSession.send_and_read_async(message, GLib.PRIORITY_DEFAULT, null, (session, result) => {
            if (this._destroyed) return;
            try {
                const bytes = session.send_and_read_finish(result);
                const current = JSON.parse(imports.byteArray.toString(bytes.get_data())).current;
                this._weatherCondition.set_text(this._condition(current.weather_code) + '   ' + Math.round(current.temperature_2m) + '°C');
                this._weatherDetails.set_text('Sensación ' + Math.round(current.apparent_temperature) + '°  ·  Humedad ' + current.relative_humidity_2m + '%');
            } catch (e) {
                this._weatherCondition.set_text('Clima no disponible');
                this._weatherDetails.set_text('');
                global.logError('macOS-style widgets: weather request failed', e);
            }
        });
    }

    _condition(code) {
        if (code === 0) return 'Despejado';
        if (code <= 3) return 'Parcialmente nublado';
        if (code <= 48) return 'Niebla';
        if (code <= 67) return 'Lluvia';
        if (code <= 77) return 'Nieve';
        if (code <= 82) return 'Chubascos';
        return 'Tormenta';
    }

    on_desklet_removed() {
        this._destroyed = true;
        this._timerIds.forEach(id => GLib.source_remove(id));
        if (this._weatherSession) this._weatherSession.abort();
    }
}

function main(metadata, deskletId) {
    return new MacWidgets(metadata, deskletId);
}
