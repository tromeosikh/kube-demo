package com.ikh.kube.demo;

import jakarta.websocket.server.PathParam;
import org.springframework.data.crossstore.ChangeSetPersister;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.client.HttpClientErrorException;

@RestController
@RequestMapping("/api/books")
public class BookController {

    private final BookRepository repository;

    public BookController(BookRepository repository) {
        this.repository = repository;
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    public BookResponse createBook(@RequestBody BookRequest request) {
        Book book = new Book(
                request.title(),
                request.author(),
                request.isbn()
        );
        repository.save(book);
        return new BookResponse(book.getId(), book.getTitle(), book.getAuthor(), book.getIsbn());
    }

    @GetMapping("/{id}")
    @ResponseStatus(HttpStatus.OK)
    public BookResponse retrieveBook(@PathVariable Long id) {
        var book = repository.findById(id).orElseThrow(() -> new RuntimeException("Book with id " + id + " not found"));
        return new BookResponse(book.getId(), book.getTitle(), book.getAuthor(), book.getIsbn());
    }

}
