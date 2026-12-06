#pragma once

// Which apps are using the laptop the most. Processes are grouped by the
// program they run, so Chromium's dozens of helpers count as one Chromium.
// Parsing and ranking are pure; readProcesses() and the Hyprland calls do
// the reading.

#include <QByteArray>
#include <QHash>
#include <QList>
#include <QString>

namespace apps {

struct Process {
    QString program; // path of the executable, the grouping key
    QString comm;    // the kernel's short name, used when there is no window
    quint64 ticks = 0;
    quint64 rssPages = 0;
    quint64 start = 0; // boot-relative start time; tells a reused pid apart
};

struct Window {
    int pid = 0;
    QString address;
    QString appClass;
};

struct Usage {
    QString name;
    double cpu = 0; // percent of the whole machine
    quint64 memoryBytes = 0;
    QStringList windows; // Hyprland addresses; empty means a background program
    QList<int> pids;
    QList<quint64> starts;  // start time of each pid, to tell a reused pid apart
    bool essential = false; // keeps the desktop running; never offered for ending
    double cpuSeconds = 0;  // processor time used since each process started
};

// Fills comm, ticks (utime + stime), start time and resident pages from
// /proc/<pid>/stat. The name sits in parentheses and may itself contain
// spaces and parentheses, so fields are counted from the last ')'.
bool parseStat(const char *data, qsizetype length, Process &process);
bool parseStat(const QByteArray &stat, Process &process);

QList<Window> parseClients(const QByteArray &json);

// "com.mitchellh.ghostty" → "ghostty", "vivaldi-stable" → "vivaldi".
QString friendlyName(const QString &appClass);

// Groups the processes, charges each group the processor time it used
// between the two samples, and returns the hungriest first.
// With `byLifetime`, ranks by processor time used since each process started
// instead: the apps that have cost the most battery while they've been open.
QList<Usage> rank(const QHash<int, Process> &before, const QHash<int, Process> &now,
                  quint64 totalTicksElapsed, quint64 pageSize, const QList<Window> &windows, int limit,
                  bool byLifetime = false, double ticksPerSecond = 100);

// One row of the details page: a single process, not a group.
struct ProcessUsage {
    int pid = 0;
    quint64 start = 0;
    QString name;
    double cpu = 0;
    quint64 memoryBytes = 0;
    bool essential = false;
};

// Programs the desktop session stands on: ending one logs the user out or
// breaks sound, the bar or the screen. Keel never ends them, even by force.
bool isEssential(const QString &comm);

// The key processes are grouped by: the program, except that scripts run
// by an interpreter (python, node …) are told apart by their own name, so
// one Python tool is never mistaken for another.
QString groupKey(const Process &process);

// The busiest processes, or with a filter every process whose name contains
// it (any case) or whose pid starts with it.
QList<ProcessUsage> topProcesses(const QHash<int, Process> &before, const QHash<int, Process> &now,
                                 quint64 totalTicksElapsed, quint64 pageSize, bool byMemory, int limit,
                                 const QString &filter = {});

// Reads /proc/<pid>/cmdline on demand for a single selected process, returning
// a clean single-line string (empty if gone or unreadable).
QString readCommandLine(int pid);

// Every process of the user's own, except Keel itself. Processes already in
// `known` keep their program path, so a steady machine costs one small read
// per process rather than three.
QHash<int, Process> readProcesses(const QHash<int, Process> &known);

// Asks one of the user's own processes to exit (SIGTERM), which lets it save
// and clean up, or with `force` stops it outright (SIGKILL) for one that
// won't listen. `start` is the start time seen when the user was asked: if
// the pid now belongs to a different process, nothing is sent. Returns false
// when it isn't theirs, is essential, or is already gone.
bool endProcess(int pid, quint64 start, bool force);

} // namespace apps
