#import <AppKit/AppKit.h>
// dari jendela.m
extern NSString *Serial;
void catat(NSString *s);
NSWindow *jendelaAndroid(void);
// dari masukan.m
void pasangMasukan(void);
BOOL kirimKode(int kodeLinux, BOOL turun);
BOOL ketuk(int kodeLinux);
void perintah(NSString *perintahAndroid);
BOOL tigaJariAktif(void);
void *simbol(const char *nama);
// dipakai juga oleh pengujian
void gulirMulai(NSPoint p);
void gulirGerak(NSRect layar, CGFloat dx, CGFloat dy);
void gulirSelesai(void);
void cubitMulai(NSRect layar, NSPoint p);
void cubitGerak(NSRect layar, CGFloat m);
void cubitSelesai(void);
void menuKonteks(NSPoint p);
void bingkaiTrackpad(int sumber, int jari, NSPoint tengah, double waktu);
